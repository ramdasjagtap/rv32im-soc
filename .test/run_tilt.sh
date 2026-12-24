#!/usr/bin/env bash
# run_tilt.sh - the step 14a-4 board program, sw/examples/tilt.c, on fpga_top in simulation
#
#   .test/run_tilt.sh            (or: make test-tilt)
#
# tilt.c reads the MPU6050 by interrupts and shows the x tilt on LD4: one way red, the other
# way blue. Built with PERIOD_MS=2. Two runs; the sensor model is turned at 7 ms:
#   A: half tilted to + (0.5 g), then fully to -      B: flat, then half tilted to -
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
mkdir -p "$OUT"
export CDEFS=-DPERIOD_MS=2

if grep -q '___[A-Z]___' sw/examples/tilt.c; then
  echo "FAIL  sw/examples/tilt.c still has blanks:"
  grep -n '___[A-Z]___' sw/examples/tilt.c | sed 's/^/      line /'
  exit 1
fi
make -s fpga-hex PROG=tilt > "$OUT/tilt_build.log" 2>&1 || { echo "FAIL  BUILD FAILED:"; tail -20 "$OUT/tilt_build.log"; exit 2; }
make -s fpga-sim PROG=tilt ARGS="+ms=14 +light +ax=8192 +ax_at=7 +ax_to=-16384" > "$OUT/tilt_a.log" 2>&1
vvp -n build/fpga/tilt/board.vvp +ms=14 +light +ax=0 +ax_at=7 +ax_to=-8192 > "$OUT/tilt_b.log" 2>&1
python3 - "$OUT/tilt_a.log" "$OUT/tilt_b.log" <<'PY'
import re, sys
fails, n = [], 0
def check(ok, what, detail):
    global n
    n += 1
    print(("PASS  " if ok else "FAIL  ") + what + ("" if ok else "\n      " + detail))
    if not ok: fails.append(what)
def run(path):
    log = open(path, errors="replace").read()
    L = [tuple(float(x) for x in m) for m in re.findall(r"LIGHT: +([\d.]+) ms  red +([\d.]+) %  green +([\d.]+) %  blue +([\d.]+) %", log)]
    if len(L) < 13:
        print("FAIL  no LED measurement:\n" + log[-2000:]); sys.exit(1)
    t = "ms: red/green/blue %  " + "  ".join(f"{x[0]:.0f}: {x[1]:.0f}/{x[2]:.0f}/{x[3]:.0f}" for x in L)
    m = re.search(r"(\d+) I2C errors", log)
    return log, L[6], L[12], t, m and int(m.group(1))
near = lambda a, b: abs(a - b) <= 2
log, u, v, t, e = run(sys.argv[1])
check("tilt me" in log, "the text on the UART", "it is missing")
check(near(u[1], 32.8) and u[3] == 0, f"half tilted (0.5 g): red 33 %, blue off (red {u[1]:.0f} %, blue {u[3]:.0f} %)", t)
check(v[1] == 0 and near(v[3], 100), f"then fully the other way: blue 100 %, red off (red {v[1]:.0f} %, blue {v[3]:.0f} %)", t)
err = e
log, u, v, t, e = run(sys.argv[2])
check(u[1] == 0 and u[3] == 0, f"flat: dark (red {u[1]:.0f} %, blue {u[3]:.0f} %)", t)
check(v[1] == 0 and near(v[3], 32.8), f"then half tilted the other way: blue 33 % (red {v[1]:.0f} %, blue {v[3]:.0f} %)", t)
check(max(u[2], v[2]) == 0 and err == 0 and e == 0, "green stays off, no I2C errors", t + f"  errors {err}, {e}")
print()
print(f"ALL PASS ({n} checks)" if not fails else f"{len(fails)} of {n} checks FAILED")
sys.exit(1 if fails else 0)
PY
