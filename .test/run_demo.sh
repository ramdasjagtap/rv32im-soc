#!/usr/bin/env bash
# run_demo.sh - the step 9e board demo, sw/examples/demo.c, on fpga_top in simulation
#
#   .test/run_demo.sh            (or: make test-demo)
#
# The terminal types 26 keys, one per millisecond, while main counts primes. Checks:
#   1. every key comes back, in upper case, in order          (the UART interrupt)
#   2. with the echoed letters removed, every line main prints
#      is complete: "round N: 168 primes, ticks T, keys K"     (no character of main lost)
#   3. round goes 0, 1, 2, ... and ticks keeps rising          (main works between interrupts)
#   4. the last line counts all 26 keys                        (keys is volatile and shared)
#   5. LD3 toggles about once per millisecond                  (the timer interrupt)
set -u
cd "$(dirname "$0")/.."
KEYS=${KEYS:-abcdefghijklmnopqrstuvwxyz}
MS=${MS:-36}
OUT=.test/out
mkdir -p "$OUT"

make -s fpga-sim PROG=${PROG:-demo} ARGS="+keys=$KEYS +ms=$MS" > "$OUT/demo.log" 2>&1
python3 - "$KEYS" "$MS" "$OUT/demo.log" <<'EOF'
import re, sys
keys, ms, log = sys.argv[1], int(sys.argv[2]), open(sys.argv[3], errors="replace").read()
if "board simulation of" not in log:
    print("BUILD FAILED:"); print(log[-2000:]); sys.exit(2)
body = log.split("board simulation of", 1)[1].split("\n", 1)[1]
text = body.split("\nBOARD:", 1)[0] if "\nBOARD:" in body else body
board = "\n".join(l for l in body.splitlines() if l.startswith("BOARD:"))
fails, n = [], 0

def check(ok, what, detail=""):
    global n
    n += 1
    print(("PASS  " if ok else "FAIL  ") + what + ("" if ok else "\n      " + detail))
    if not ok: fails.append(what)

echo = "".join(re.findall(r"[A-Z]", text))
check(echo == keys.upper(), f"1. all {len(keys)} keys echoed in upper case, in order",
      f"typed {keys.upper()!r}, got back {echo!r}")

lines = re.sub(r"[A-Z]", "", text).split("\n")
done = [l for l in lines[:-1]]            # the last line may still be printing
pat = re.compile(r"^round (\d+): (\d+) primes, ticks (\d+), keys (\d+)$")
bad = [l for l in done if not pat.match(l)]
check(len(done) >= 3 and not bad, "2. every line of main is complete (no character lost)",
      f"{len(done)} complete lines; broken ones: {bad[:3]!r}" if bad else f"only {len(done)} complete lines in {ms} ms")

m = [pat.match(l) for l in done if pat.match(l)]
rounds = [int(x.group(1)) for x in m]
primes = {int(x.group(2)) for x in m}
ticks = [int(x.group(3)) for x in m]
check(rounds == list(range(len(rounds))) and primes == {168} and all(b > a for a, b in zip(ticks, ticks[1:])),
      "3. rounds 0,1,2..., 168 primes each, ticks rising",
      f"rounds {rounds}, primes {sorted(primes)}, ticks {ticks}")

last = int(m[-1].group(4)) if m else -1
check(last == len(keys), f"4. the last line counts all {len(keys)} keys", f"last line says keys {last}")

t = re.search(r"LD3 changed (\d+) times.*every ([\d.]+) ms", board)
ok = bool(t) and int(t.group(1)) >= ms - 3 and 0.9 <= float(t.group(2)) <= 1.1
check(ok, "5. LD3 toggles about every 1 ms (the timer interrupt)",
      t.group(0) if t else "LD3 never changed")

print()
print(f"ALL PASS ({n} checks)" if not fails else f"{len(fails)} of {n} checks FAILED")
sys.exit(1 if fails else 0)
EOF
