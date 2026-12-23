#!/usr/bin/env bash
# run_imu_irq.sh - the step 13a-4 board program, sw/examples/imu_irq.c, on fpga_top in simulation
#
#   .test/run_imu_irq.sh         (or: make test-imu-irq)
#
# imu_irq.c reads 14 bytes from the MPU6050 by interrupts, 20 commands per reading, while main
# counts loops. Built here with PERIOD_MS=8, so two rounds fit in 14 ms. Two runs:
#   A: with the MPU6050 model on Pmod JB (its values are in .test/sim_models/mpu6050.v)
#   B: +no_mpu, nothing plugged in: it prints only "no answer at 0x68" and ends
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
mkdir -p "$OUT"
export CDEFS=-DPERIOD_MS=8

if grep -q '___[A-Z]___' sw/examples/imu_irq.c; then
  echo "FAIL  sw/examples/imu_irq.c still has blanks:"
  grep -n '___[A-Z]___' sw/examples/imu_irq.c | sed 's/^/      line /'
  exit 1
fi
make -s fpga-sim PROG=imu_irq ARGS="+ms=14" > "$OUT/imu_irq_a.log" 2>&1
make -s fpga-sim PROG=imu_irq ARGS="+ms=14 +no_mpu" > "$OUT/imu_irq_b.log" 2>&1
python3 - "$OUT/imu_irq_a.log" "$OUT/imu_irq_b.log" <<'PY'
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
        print("FAIL  BUILD FAILED:"); print(log[-2500:]); sys.exit(2)
    body = log.split("board simulation of", 1)[1].split("\n", 1)[1]
    text = [l.strip() for l in body.split("\nBOARD:", 1)[0].splitlines() if l.strip()]
    m = re.search(r"MPU6050: (\d+) STARTs, (\d+) STOPs, (\d+) bytes read, (\d+) registers written, (\d+) I2C errors", body)
    return text, [int(x) for x in m.groups()] if m else None, "done (LD2 on)" in body

text, bus, _ = run(sys.argv[1])
got = f"got {text}"
check(len(text) >= 3 and text[:2] == ["az mg 1000", "t cC 2501"], "A: az = 1000 mg and 25.01 C, read by interrupts", got)
loops = [int(l.split()[1]) for l in text if re.fullmatch(r"loops \d+", l)]
check(len(loops) >= 1 and min(loops) > 3000, f"A: main kept running during the reading (loops: {loops}, want more than 3000)", got)
check(len(text) == 6 and text[3:5] == text[:2], "A: a second round works too", got)
check(bus == [5, 3, 28, 1, 0], "A: on the wires: 2 STARTs, 14 bytes and 1 STOP per reading, no errors",
      f"[STARTs, STOPs, bytes read, registers written, errors] = {bus}, want [5, 3, 28, 1, 0]")
text, _, done = run(sys.argv[2])
check(text == ["no answer at 0x68"] and done, "B (no MPU6050): prints no answer at 0x68, and ends", f"got {text!r}, ended: {done}")

print()
print(f"ALL PASS ({n} checks)" if not fails else f"{len(fails)} of {n} checks FAILED")
sys.exit(1 if fails else 0)
PY
