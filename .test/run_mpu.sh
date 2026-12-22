#!/usr/bin/env bash
# run_mpu.sh - the step 12c-2 board program, sw/examples/mpu.c, on fpga_top in simulation
#
#   .test/run_mpu.sh             (or: make test-mpu)
#
# Two runs on the board simulation:
#   A: with the MPU6050 model on Pmod JB. mpu.c reads register 0x75 and prints
#        WHO_AM_I: 00000068
#        MPU6050 found
#   B: +no_mpu, nothing plugged in: no ACK for the address, and mpu.c prints only
#        no answer at 0x68
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
mkdir -p "$OUT"
P=${PROG:-mpu}
EXTRA=""
[ -n "${CODE_DIR:-}" ] && EXTRA="$EXTRA CODE_DIR=$CODE_DIR"
[ -n "${FPGA_TOP_V:-}" ] && EXTRA="$EXTRA FPGA_TOP_V=$FPGA_TOP_V"

make -s fpga-sim PROG=$P $EXTRA ARGS="+ms=15" > "$OUT/mpu_a.log" 2>&1
make -s fpga-sim PROG=$P $EXTRA ARGS="+ms=15 +no_mpu" > "$OUT/mpu_b.log" 2>&1
python3 - "$OUT/mpu_a.log" "$OUT/mpu_b.log" <<'PY'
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
        print("BUILD FAILED:"); print(log[-2500:]); sys.exit(2)
    body = log.split("board simulation of", 1)[1].split("\n", 1)[1]
    text = [l.strip() for l in body.split("\nBOARD:", 1)[0].splitlines() if l.strip()]
    m = re.search(r"MPU6050: (\d+) STARTs, (\d+) STOPs, (\d+) bytes read, (\d+) registers written, (\d+) I2C errors", body)
    return text, [int(x) for x in m.groups()] if m else None, "done (LD2 on)" in body

text, bus, done = run(sys.argv[1])
check(text == ["WHO_AM_I: 00000068", "MPU6050 found"], "A: prints WHO_AM_I: 00000068, then MPU6050 found", f"got {text!r}")
check(done, "A: the program ends (return 0 from main)", "no EXIT within 15 ms")
if bus is None:
    check(False, "A: the I2C pins move", "the MPU6050 saw no START: i2c_scl and i2c_sda connected in fpga_top?")
else:
    check(bus == [2, 1, 1, 0, 0], "A: on the wires: START, repeated START, 1 byte read, STOP, no errors",
          f"{bus[0]} STARTs (want 2), {bus[1]} STOPs (1), {bus[2]} bytes read (1; more: ACK after the last byte?), {bus[3]} registers written (0), {bus[4]} errors (0)")
text, bus, done = run(sys.argv[2])
check(text == ["no answer at 0x68"] and done, "B (no MPU6050): prints no answer at 0x68, and ends", f"got {text!r}, ended: {done}")

print()
print(f"ALL PASS ({n} checks)" if not fails else f"{len(fails)} of {n} checks FAILED")
sys.exit(1 if fails else 0)
PY
