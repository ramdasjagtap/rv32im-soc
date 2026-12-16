#!/usr/bin/env python3
"""load.py - send a program to the bootloader on the board, then be its terminal.

    python3 sw/load.py build/sw-rv32im-boot/fib/prog.elf            (make load PROG=fib)
    python3 sw/load.py prog.elf --port /dev/ttyUSB2 --no-term

The board must be IN the bootloader: right after `make fpga-program PROG=boot`, or after
pressing BTN0. The program must be built for it (BOOT=1 sw/build.sh: code at 0x200).

It sends the packet of boot/packet.py (0x55, lengths, words, data, checksum), waits for
the bootloader's answer ('K' = loaded and running, 'E' = checksum wrong), and then shows
everything the program prints. You can type to it as well (get_char). Exit: Ctrl-]
"""

import argparse
import glob
import os
import sys
import time

sys.path.insert(
    0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "boot")
)
import packet  # noqa: E402  (boot/packet.py: the same format the testbench sends)

try:
    import serial
except ImportError:
    sys.exit("pyserial is missing: pip install pyserial")


def find_port():
    """The USB-serial adapter: any /dev/serial/by-id entry that is NOT the board's own
    FTDI chip (Xilinx_TUL: JTAG and the ARM's UART)."""
    ports = [p for p in sorted(glob.glob("/dev/serial/by-id/*")) if "Xilinx" not in p]
    if len(ports) == 1:
        return ports[0]
    if not ports:
        sys.exit("no USB-serial adapter found in /dev/serial/by-id (is it plugged in?)")
    sys.exit("several adapters found, choose one with --port:\n  " + "\n  ".join(ports))


def main():
    ap = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    ap.add_argument("elf")
    ap.add_argument("--port", default=None)
    ap.add_argument("--baud", type=int, default=115200)
    ap.add_argument("--no-term", action="store_true", help="exit after the answer")
    a = ap.parse_args()

    pkt = packet.packet(a.elf)
    port = a.port or find_port()
    try:
        s = serial.Serial(port, a.baud, timeout=0.1)
    except (serial.SerialException, OSError) as e:
        sys.exit(f"cannot open {port}: {e}")
    s.reset_input_buffer()
    words = int.from_bytes(pkt[1:5], "little")
    print(
        f"{os.path.basename(port)}: sending {a.elf} ({words} instruction words, "
        f"{len(pkt)} bytes, {len(pkt) * 10 / a.baud * 1000:.0f} ms) ...",
        flush=True,
    )
    s.write(pkt)
    s.flush()

    t0, answer = time.time(), b""
    while time.time() - t0 < 3.0 and not answer:
        answer = s.read(1)
    if answer == b"K":
        print(
            "bootloader: K (loaded, running at 0x200)"
            + ("" if a.no_term else ". Terminal open, Ctrl-] to quit.\n"),
            flush=True,
        )
    elif answer == b"E":
        sys.exit(
            "bootloader: E (checksum wrong: a byte got lost or changed). Try again."
        )
    elif answer:
        sys.exit(
            f"unexpected answer {answer!r}: is the board running a program instead of the "
            f"bootloader? Press BTN0 and try again."
        )
    else:
        sys.exit(
            "no answer within 3 s. Is the bootloader bitstream loaded (make fpga-program "
            "PROG=boot)? Press BTN0 (a loaded program may still be running) and try again.\n"
            "Check the wires: adapter TXD -> Pmod JA pin 2, RXD <- pin 1, GND."
        )
    if a.no_term:
        time.sleep(0.5)
        sys.stdout.write(s.read(4096).decode("utf-8", "replace"))
        return
    from serial.tools.miniterm import Miniterm

    m = Miniterm(s, echo=False, eol="lf")
    m.exit_character = chr(0x1D)  # Ctrl-]
    m.set_rx_encoding("utf-8", "replace")
    m.set_tx_encoding("utf-8")
    m.start()
    try:
        m.join(True)
    except KeyboardInterrupt:
        pass
    m.join()
    m.close()


if __name__ == "__main__":
    main()
