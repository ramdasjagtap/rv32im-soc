#!/usr/bin/env bash
# run_imu.sh - the step 12c-3 board program, sw/examples/imu.c, on fpga_top in simulation
#
#   .test/run_imu.sh             (or: make test-imu)
#
# imu.c wakes the MPU6050, then repeats: read 14 bytes from 0x3B, print 7 values in real units,
# wait PERIOD_MS. Built here with PERIOD_MS=5, so two rounds fit in 25 ms. Two runs:
#   A: with the MPU6050 model on Pmod JB (its values are in .test/sim_models/mpu6050.v)
#   B: +no_mpu, nothing plugged in: it prints only "no answer at 0x68" and ends
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
mkdir -p "$OUT"
export CDEFS=-DPERIOD_MS=5

make -s fpga-sim PROG=imu ARGS="+ms=25" > "$OUT/imu_a.log" 2>&1
make -s fpga-sim PROG=imu ARGS="+ms=25 +no_mpu" > "$OUT/imu_b.log" 2>&1
python3 - "$OUT/imu_a.log" "$OUT/imu_b.log" <<'PY'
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

WANT = ["ax mg 15", "ay mg -15", "az mg 1000", "t cC 2501", "gx mdps 122", "gy mdps -122", "gz mdps 0"]
text, bus, _ = run(sys.argv[1])
check(text[:7] == WANT, "A: the 7 values in real units", f"got  {text[:7]}\n      want {WANT}")
check(text[7:] == WANT, "A: a second round after PERIOD_MS, and no third one yet (wait_ms)", f"after round 1: {text[7:]}")
check(bus is not None and bus[2] == 28 and bus[3:] == [1, 0],
      "A: on the wires: 14 bytes per round, 1 register written (wake up), no errors",
      f"[STARTs, STOPs, bytes read, registers written, errors] = {bus}")
text, _, done = run(sys.argv[2])
check(text == ["no answer at 0x68"] and done, "B (no MPU6050): prints no answer at 0x68, and ends", f"got {text!r}, ended: {done}")

print()
print(f"ALL PASS ({n} checks)" if not fails else f"{len(fails)} of {n} checks FAILED")
sys.exit(1 if fails else 0)
PY
