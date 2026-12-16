#!/usr/bin/env bash
# run_flash.sh - the step 11b board program, sw/examples/flash.c, on fpga_top in simulation
#
#   .test/run_flash.sh           (or: make test-flash)
#
# flash.c reads the JEDEC ID of the W25Q64 on Pmod JB (command 9F) in mode 0 and in mode 3
# and prints:
#   mode 0: JEDEC ID 00ef4017
#   mode 3: JEDEC ID 00ef4017
#   W25Q64 found                      (or "no W25Q64" when an ID is wrong)
# Two runs on the board simulation:
#   A: with the flash model (.test/sim_models/w25q64.v): both IDs right, every command clean
#   B: with +spi_loop (a wire from MOSI to MISO, no flash): the IDs must be 00000000 and the
#      program must say "no W25Q64" - it really reads the wire
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
mkdir -p "$OUT"
P=${PROG:-flash}
EXTRA=""
[ -n "${CODE_DIR:-}" ] && EXTRA="$EXTRA CODE_DIR=$CODE_DIR"
[ -n "${FPGA_TOP_V:-}" ] && EXTRA="$EXTRA FPGA_TOP_V=$FPGA_TOP_V"

make -s fpga-sim PROG=$P $EXTRA ARGS="+ms=20" > "$OUT/flash_a.log" 2>&1
make -s fpga-sim PROG=$P $EXTRA ARGS="+ms=20 +spi_loop" > "$OUT/flash_b.log" 2>&1
python3 - "$OUT/flash_a.log" "$OUT/flash_b.log" <<'PY'
import re, sys
fails, n = [], 0
def check(ok, what, detail):
    global n
    n += 1
    print(("PASS  " if ok else "FAIL  ") + what + ("" if ok else "\n      " + detail))
    if not ok: fails.append(what)

def run(path):
    log = open(path, errors="replace").read()
    if "board simulation of" not in log:
        print("BUILD FAILED:"); print(log[-2000:]); sys.exit(2)
    body = log.split("board simulation of", 1)[1].split("\n", 1)[1]
    text = [l.strip() for l in body.split("\nBOARD:", 1)[0].splitlines() if l.strip()]
    m = re.search(r"SPI flash: (\d+) commands, (\d+) page programs, (\d+) erases, (\d+) ignored.*?, (\d+) cut in a byte, (\d+) MOSI timing errors, (\d+) SCLK edges", body)
    spi = tuple(int(x) for x in m.groups()) if m else None
    return text, spi, "done (LD2 on)" in body

text, spi, done = run(sys.argv[1])
want = ["mode 0: JEDEC ID 00ef4017", "mode 3: JEDEC ID 00ef4017", "W25Q64 found"]
check(text == want, "A: prints the JEDEC ID EF 40 17 in mode 0 and in mode 3, then W25Q64 found",
      f"got {text!r}")
check(done, "A: the program ends (return 0 from main)", "no EXIT within 20 ms")
if spi is None:
    check(False, "A: the SPI pins move", "no SCLK edges while CS was low: spi_* connected in fpga_top and soc?")
else:
    cmds, prog, erase, ign, cut, timing, edges = spi
    check(cmds == 2 and edges == 128, "A: 2 commands, 8 bytes, 128 SCLK edges",
          f"{cmds} commands, {edges} SCLK edges (CS low once per ID read, 4 bytes each)")
    check(timing == 0 and cut == 0, "A: MOSI never changes at a rising SCLK edge, CS never rises inside a byte",
          f"{timing} MOSI timing errors (mode 1 or 2?), {cut} commands cut in a byte")

text, spi, done = run(sys.argv[2])
want = ["mode 0: JEDEC ID 00000000", "mode 3: JEDEC ID 00000000", "no W25Q64"]
check(text == want, "B (+spi_loop, no flash): the IDs read 00000000 and the program says no W25Q64",
      f"got {text!r}")

print()
print(f"ALL PASS ({n} checks)" if not fails else f"{len(fails)} of {n} checks FAILED")
sys.exit(1 if fails else 0)
PY
