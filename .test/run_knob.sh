#!/usr/bin/env bash
# run_knob.sh - the step 16a-4 board program, sw/examples/knob.c, on fpga_top in simulation
#
#   .test/run_knob.sh            (or: make test-knob)
#
# knob.c shows the voltage at A0 as the brightness of LD4 red, and prints it with the chip
# temperature. Built with PRINT_MS=5. Two runs with a noisy A0 (+-200 around the value):
#   A: 1.0 V, then 3.0 V from 7 ms on, chip at 31.00 C      B: 0 V (no noise), chip at 32.11 C
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
mkdir -p "$OUT"
export CDEFS=-DPRINT_MS=5

[ -f sw/examples/knob.c ] || { echo "FAIL  sw/examples/knob.c does not exist yet"; exit 1; }
if grep -q '___[A-Z]___' sw/examples/knob.c; then
  echo "FAIL  sw/examples/knob.c still has blanks:"
  grep -n '___[A-Z]___' sw/examples/knob.c | sed 's/^/      line /'
  exit 1
fi
make -s fpga-hex PROG=knob > "$OUT/knob_build.log" 2>&1 || { echo "FAIL  BUILD FAILED:"; tail -20 "$OUT/knob_build.log"; exit 2; }
make -s fpga-sim PROG=knob ARGS="+ms=16 +light +a0=1241 +a0_noise=200 +a0_at=7 +a0_to=3723" > "$OUT/knob_a.log" 2>&1
vvp -n build/fpga/knob/board.vvp +ms=9 +light +a0=0 +temp=2481 > "$OUT/knob_b.log" 2>&1
python3 - "$OUT/knob_a.log" "$OUT/knob_b.log" <<'PY'
import re, sys
fails, n = [], 0
def check(ok, what, detail):
    global n
    n += 1
    print(("PASS  " if ok else "FAIL  ") + what + ("" if ok else "\n      " + detail))
    if not ok: fails.append(what)
def run(path):
    log = open(path, errors="replace").read()
    if "BOARD:" not in log:
        print("FAIL  the simulation did not run:\n" + log[-1500:]); sys.exit(2)
    L = [float(x) for x in re.findall(r"LIGHT: +[\d.]+ ms  red +([\d.]+) %", log)]
    GB = [float(x) for m in re.findall(r"LIGHT: +[\d.]+ ms  red +[\d.]+ %  green +([\d.]+) %  blue +([\d.]+) %", log) for x in m]
    text = log.split("BOARD:")[0]
    lines = re.findall(r"A0 *(-?\d+) *mV +chip *([-\d.]+) *C", text)
    return text, L, GB, lines
near = lambda a, b, d: abs(a - b) <= d
text, L, GB, lines = run(sys.argv[1])
show = "it printed:\n" + "\n".join("        " + x for x in text.splitlines() if x.strip() and not x.startswith("board sim"))
check(len(lines) >= 2, "it prints lines like:  A0 999 mV  chip 31.00 C", show)
lines = lines or [("-1", "?")]
check(near(int(lines[0][0]), 1000, 2), f"1.0 V at A0: {lines[0][0]} mV", show + "\n      want 999 or 1000. If it is about 160 mV off: average 16 NEW samples")
check(near(int(lines[-1][0]), 3000, 2), f"3.0 V at A0: {lines[-1][0]} mV", show)
check(lines[0][1] == "31.00", f"chip temperature 31.00 C (got {lines[0][1]})", show + "\n      always two digits after the point: 31.00, not 31.0")
light = "red % per ms: " + " ".join(f"{x:.0f}" for x in L)
check(near(L[5], 30.3, 1), f"1.0 V: LD4 red is on for 30 % of the time ({L[5]:.0f} %)", light)
check(near(L[-2], 90.9, 1), f"3.0 V: LD4 red is on for 91 % of the time ({L[-2]:.0f} %)", light)
text, L, GB2, lines = run(sys.argv[2])
check(bool(lines) and int(lines[0][0]) == 0 and max(L[4:]) == 0, "0 V: 0 mV, and LD4 is dark", "red % per ms: " + " ".join(f"{x:.0f}" for x in L))
check(bool(lines) and lines[0][1] == "32.11", "a warmer chip: 32.11 C", "it printed: " + text[-200:])
check(max(GB + GB2) == 0, "green and blue stay off", "PWM_ENABLE must switch on the red channel only")
print()
print(f"ALL PASS ({n} checks)" if not fails else f"{len(fails)} of {n} checks FAILED")
sys.exit(1 if fails else 0)
PY
