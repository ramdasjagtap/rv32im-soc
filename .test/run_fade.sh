#!/usr/bin/env bash
# run_fade.sh - the step 14a-3 board program, sw/examples/fade.c, on fpga_top in simulation
#
#   .test/run_fade.sh            (or: make test-fade)
#
# fade.c fades LD4 in and out: red, green, blue. Built here with STEP_US=15 (6.7 ms per
# colour) and run for 14 ms with +light: tb_board then prints how long each colour of LD4
# was on in every millisecond, and checks the wiring of channel 3 (pwm_pin).
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
mkdir -p "$OUT"
export CDEFS=-DSTEP_US=15

if grep -q '___[A-Z]___' sw/examples/fade.c; then
  echo "FAIL  sw/examples/fade.c still has blanks:"
  grep -n '___[A-Z]___' sw/examples/fade.c | sed 's/^/      line /'
  exit 1
fi
make -s fpga-sim PROG=fade ARGS="+ms=14 +light" > "$OUT/fade.log" 2>&1
python3 - "$OUT/fade.log" <<'PY'
import re, sys
fails, n = [], 0
def check(ok, what, detail):
    global n
    n += 1
    print(("PASS  " if ok else "FAIL  ") + what + ("" if ok else "\n      " + detail))
    if not ok: fails.append(what)

log = open(sys.argv[1], errors="replace").read()
if "board simulation of" not in log:
    print("FAIL  BUILD FAILED:"); print(log[-2500:]); sys.exit(2)
check("fade: red, green, blue" in log, "the text on the UART", "it is missing")
L = [tuple(float(x) for x in m) for m in re.findall(r"LIGHT: +([\d.]+) ms  red +([\d.]+) %  green +([\d.]+) %  blue +([\d.]+) %", log)]
R, G, B = [x[1] for x in L[:6]], [x[2] for x in L[7:13]], [x[3] for x in L]
table = "ms: red/green/blue %  " + "  ".join(f"{x[0]:.0f}: {x[1]:.0f}/{x[2]:.0f}/{x[3]:.0f}" for x in L)
if len(L) < 13:
    print("FAIL  no LED measurement:\n" + log[-1200:]); sys.exit(1)
def hill(v):                       # up, then down, with a dark start and a bright top
    p = v.index(max(v))
    return max(v) > 60 and v[0] < 15 and all(a <= b for a, b in zip(v[:p], v[1:p+1])) and all(a >= b for a, b in zip(v[p:], v[p+1:]))
check(hill(R), "red fades in and out", table)
check(max(x[2] for x in L[:6]) == 0 and max(B) == 0, "while red fades, green and blue are off", table)
check(hill(G) and max(x[1] for x in L[8:13]) == 0, "then green fades in and out, and red is off", table)
total = sum(x[1] for x in L) / 6.72      # one fade in and out takes 2 * 224 * 15 us = 6.72 ms
check(25 < total < 41, f"brightness is a square, not a straight line (red: {total:.0f} % on average; a square gives 33, a line 50)", table)
check("LIGHT: channel 3 reaches pwm_pin and not LD4" in log, "channel 3 reaches pwm_pin (Pmod JB pin 8), and LD4 stays with the GPIO", "see the last LIGHT line of .test/out/fade.log")
print()
print(f"ALL PASS ({n} checks)" if not fails else f"{len(fails)} of {n} checks FAILED")
sys.exit(1 if fails else 0)
PY
