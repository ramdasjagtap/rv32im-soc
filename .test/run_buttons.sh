#!/usr/bin/env bash
# run_buttons.sh - the step 10b-3 board program, sw/examples/buttons.c, on fpga_top in simulation
#
#   .test/run_buttons.sh         (or: make test-buttons)
#
# One interrupt handler serves the UART and the GPIO, which share the external interrupt:
# it counts the presses of BTN1..BTN3 and the keys received, and toggles LD5 blue on every
# press; main counts primes below 1000 and prints a line per round:
#   round N: 168 primes, BTN1 a BTN2 b BTN3 c, keys k last 'x'
# Runs on the board simulation:
#   A: BTN2 pressed at 2 ms, held 6 ms, keys "ab" from the terminal (a clean button)
#   B: BTN3 pressed at 2 ms, held 6 ms, with +bounce: the contacts chatter 10 times on the
#      press and on the release, like a real button. Step 10b-4: with GPIO_DEBOUNCE on the
#      buttons it must count ONE press (without it, this press counted 11).
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
mkdir -p "$OUT"
P=${PROG:-buttons}

CD=${CODE_DIR:+CODE_DIR=$CODE_DIR}
make -s fpga-sim PROG=$P $CD ARGS="+press=2 +press_at=2 +hold=6 +keys=ab +ms=20" > "$OUT/buttons_a.log" 2>&1
make -s fpga-sim PROG=$P $CD ARGS="+press=3 +press_at=2 +hold=6 +bounce +ms=20" > "$OUT/buttons_b.log" 2>&1
python3 - "$OUT/buttons_a.log" "$OUT/buttons_b.log" <<'PY'
import re, sys
fails, n = [], 0
def check(ok, what, detail):
    global n
    n += 1
    print(("PASS  " if ok else "FAIL  ") + what + ("" if ok else "\n      " + detail))
    if not ok: fails.append(what)

LINE = re.compile(r"round (\d+): (\d+) primes, BTN1 (\d+) BTN2 (\d+) BTN3 (\d+), keys (\d+) last '(.)'$")
def run(path):
    log = open(path, errors="replace").read()
    if "board simulation of" not in log:
        print("BUILD FAILED:"); print(log[-2000:]); sys.exit(2)
    body = log.split("board simulation of", 1)[1].split("\n", 1)[1]
    text = body.split("\nBOARD:", 1)[0].splitlines()
    rounds = [LINE.match(l.strip()) for l in text]
    full = [m for m in rounds if m]
    other = [l for l, m in zip(text, rounds) if not m and l.strip()]
    ld5 = re.findall(r"BOARD:\s+[\d.]+ ms  LD4 \w+, LD5 (\w+)", body)
    return full, other, ld5

full, other, ld5 = run(sys.argv[1])
check(len(full) >= 1, "A: at least one complete round line in the expected format",
      f"no line like \"round 0: 168 primes, BTN1 0 BTN2 0 BTN3 0, keys 0 last '-'\"; got {other[:3]!r}")
if full:
    check(all(m.group(2) == "168" for m in full) and [int(m.group(1)) for m in full] == list(range(len(full))),
          "A: every round counts 168 primes, rounds numbered 0, 1, 2...: the interrupts don't disturb main",
          f"got {[m.group(0) for m in full]!r}")
    last = full[-1]
    check(last.group(3, 4, 5) == ("0", "1", "0"),
          "A: one press of BTN2 (held 6 ms) is counted ONCE, the other buttons 0",
          f"last line: {last.group(0)!r}")
    check(last.group(6, 7) == ("2", "b"), "A: the handler received both keys: keys 2 last 'b'",
          f"last line: {last.group(0)!r}")
check(ld5 == ["blue"], "A: LD5 turns blue once (OUT_TGL in the handler) and stays blue",
      f"LD5 changes {ld5!r}")

full, other, ld5 = run(sys.argv[2])
if full:
    last = full[-1]
    check(last.group(3, 4, 5) == ("0", "0", "1"),
          "B (+bounce): a press that chatters 10 times on the way in and out is counted ONCE",
          f"last line: {last.group(0)!r}  (GPIO_DEBOUNCE = GPIO_BTNS in main? soc passes io_addr[5:0]?)")
    check(ld5 == ["blue"], "B (+bounce): LD5 turns blue once", f"LD5 changes {ld5!r}")
else:
    check(False, "B (+bounce): at least one complete round line", f"got {other[:3]!r}")

print()
print(f"ALL PASS ({n} checks)" if not fails else f"{len(fails)} of {n} checks FAILED")
sys.exit(1 if fails else 0)
PY
