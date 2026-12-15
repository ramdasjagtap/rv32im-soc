#!/usr/bin/env bash
# run_rgb.sh - the step 10a board program, sw/examples/rgb.c, on fpga_top in simulation
#
#   .test/run_rgb.sh             (or: make test-rgb)
#
# The switches choose LD4's colour (0 red, 1 green, 2 blue, 3 white); a button press is
# printed once and toggles LD5 blue. Two runs on the board simulation:
#   A: SW0 on, at 3 ms SW1 instead, at 4 ms BTN2 pressed
#   B: both switches on, at 2 ms BTN3 pressed and held for 5 ms (one press, one line)
# Checks the text on the UART and every colour change of the two RGB LEDs, which only
# come out right if GPIO bits, DIR, the loop-back and the masks in C all agree. LED states
# shorter than 10 us (a few cycles between two stores) are ignored: no eye can see them.
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
mkdir -p "$OUT"
P=${PROG:-rgb}

make -s fpga-sim PROG=$P ARGS="+sw=1 +sw_at=3 +sw_to=2 +press=2 +press_at=4 +ms=6" > "$OUT/rgb_a.log" 2>&1
make -s fpga-sim PROG=$P ARGS="+sw=3 +press=3 +press_at=2 +hold=5 +ms=8" > "$OUT/rgb_b.log" 2>&1
python3 - "$OUT/rgb_a.log" "$OUT/rgb_b.log" <<'PY'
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
    text = body.split("\nBOARD:", 1)[0]
    ch = [(float(t), a, b) for t, a, b in re.findall(r"BOARD:\s+([\d.]+) ms  LD4 (\w+), LD5 (\w+)", body)]
    # a state that lasts less than 10 us is a glitch between two stores (e.g. OUT_CLR then
    # OUT_SET: about 3 clock cycles, far too short to see): keep only the states that last
    leds = []
    for i, (t, a, b) in enumerate(ch):
        if i + 1 < len(ch) and ch[i + 1][0] - t < 0.010: continue
        if not leds or leds[-1] != (a, b): leds.append((a, b))
    return [l for l in text.splitlines() if l.strip()], leds

lines, leds = run(sys.argv[1])
want = ["switches 1", "switches 2", "button 2 pressed"]
check(lines == want, "A: prints switches 1, switches 2, button 2 pressed", f"got {lines!r}")
want = [("green", "off"), ("blue", "off"), ("blue", "blue")]
check(leds == want, "A: LD4 green -> blue (switches), then LD5 blue (button)", f"LED changes {leds!r}")

lines, leds = run(sys.argv[2])
want = ["switches 3", "button 3 pressed"]
check(lines == want, "B: prints switches 3, button 3 pressed: ONCE, though the button is held 5 ms",
      f"got {lines!r}" + ("  (a held button must print once: b & ~last_btn)" if lines.count("button 3 pressed") > 1 else ""))
want = [("white", "off"), ("white", "blue")]
check(leds == want, "B: LD4 white, then LD5 blue", f"LED changes {leds!r}")

print()
print(f"ALL PASS ({n} checks)" if not fails else f"{len(fails)} of {n} checks FAILED")
sys.exit(1 if fails else 0)
PY
