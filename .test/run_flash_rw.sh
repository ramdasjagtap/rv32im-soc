#!/usr/bin/env bash
# run_flash_rw.sh - the step 11c board program, sw/examples/flash_rw.c, on fpga_top in simulation
#
#   .test/run_flash_rw.sh        (or: make test-flash-rw)
#
# flash_rw.c erases, programs and reads the 4 KB sector at 0x012000 of the W25Q64 model
# (.test/sim_models/w25q64.v, a fresh chip: every byte FF) and prints:
#   before: .............            13 bytes at 0x012000 ('.' = not printable; FF here)
#   erase: N polls                   status reads until BUSY = 0 (N >= 1)
#   erased: all FF
#   program: N polls
#   read: Hello, flash!
#   no erase: HELLO, flash!          "hELLO" programmed over "Hello" WITHOUT an erase:
#                                    bits only go 1 -> 0, so 'H' stays and 'e' loses bit 5
# and the model must have seen 1 erase, 2 page programs (both at 0x012000), nothing ignored or cut.
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
mkdir -p "$OUT"
P=${PROG:-flash_rw}
EXTRA=""
[ -n "${CODE_DIR:-}" ] && EXTRA="$EXTRA CODE_DIR=$CODE_DIR"
[ -n "${FPGA_TOP_V:-}" ] && EXTRA="$EXTRA FPGA_TOP_V=$FPGA_TOP_V"

make -s fpga-sim PROG=$P $EXTRA ARGS="+ms=30" > "$OUT/flash_rw.log" 2>&1
python3 - "$OUT/flash_rw.log" <<'PY'
import re, sys
fails, n = [], 0
def check(ok, what, detail):
    global n
    n += 1
    print(("PASS  " if ok else "FAIL  ") + what + ("" if ok else "\n      " + detail))
    if not ok: fails.append(what)

log = open(sys.argv[1], errors="replace").read()
if "board simulation of" not in log:
    print("BUILD FAILED:"); print(log[-2000:]); sys.exit(2)
body = log.split("board simulation of", 1)[1].split("\n", 1)[1]
text = [l.rstrip() for l in body.split("\nBOARD:", 1)[0].splitlines() if l.strip()]
m = re.search(r"SPI flash: (\d+) commands, (\d+) page programs, (\d+) erases, (\d+) ignored.*?, (\d+) cut in a byte, (\d+) MOSI timing errors", body)
def line(prefix):
    for l in text:
        if l.startswith(prefix): return l
    return None

check(line("before:") == "before: .............", "before: 13 bytes of a fresh chip (FF, printed as '.')", f"got {line('before:')!r}")
e = line("erase:")
pe = re.fullmatch(r"erase: (\d+) polls", e or "")
check(pe is not None and int(pe.group(1)) >= 1, "erase: polled the status register until BUSY = 0 (at least once)",
      f"got {e!r}  (0 polls: the erase never started - write enable first? or BUSY not checked)")
check(line("erased:") == "erased: all FF", "erased: the sector reads all FF", f"got {line('erased:')!r}")
p = line("program:")
pp = re.fullmatch(r"program: (\d+) polls", p or "")
check(pp is not None and int(pp.group(1)) >= 1, "program: polled the status register until BUSY = 0",
      f"got {p!r}")
check(line("read:") == "read: Hello, flash!", "read: Hello, flash! came back from the flash", f"got {line('read:')!r}")
check(line("no erase:") == "no erase: HELLO, flash!", "no erase: hELLO over Hello gives HELLO (bits only go 1 -> 0)",
      f"got {line('no erase:')!r}")
check("done (LD2 on)" in body, "the program ends (return 0 from main)", "no EXIT within 30 ms")
if m is None:
    check(False, "the flash saw commands", "no SPI activity: spi_* connected?")
else:
    cmds, prog, erase, ign, cut, timing = (int(x) for x in m.groups())
    check(erase == 1 and prog == 2 and ign == 0,
          "the flash did 1 erase and 2 page programs, none ignored (write enable each time, never while busy)",
          f"{erase} erases, {prog} page programs, {ign} ignored (without WEL, or sent while BUSY)")
    a = re.search(r"last page program at ([0-9a-f]{6}), last sector erase at ([0-9a-f]{6})", body)
    check(a is not None and a.group(1) == "012000" and a.group(2) == "012000",
          "the address went out as 3 bytes, A23..A16 first: program and erase at 012000",
          f"flash saw: {a.group(0) if a else 'no address'} (byte order? 24 bits?)")
    check(cut == 0 and timing == 0, "no command cut inside a byte, no MOSI timing errors",
          f"{cut} cut, {timing} timing errors")

print()
print(f"ALL PASS ({n} checks)" if not fails else f"{len(fails)} of {n} checks FAILED")
sys.exit(1 if fails else 0)
PY
