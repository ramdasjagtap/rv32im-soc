#!/usr/bin/env bash
# run_dma_print.sh - the step 6e program, sw/examples/dma_print.c, on fpga_top in simulation
#
#   .test/run_dma_print.sh            (or: make test-dma-print)
#
# DMA sends a text to the UART while the CPU counts. Then the CPU prints how many bytes, clocks and loops.
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
mkdir -p "$OUT"
F=sw/examples/dma_print.c
[ -f $F ] || { echo "FAIL  $F does not exist yet"; exit 1; }
if grep -q '___[A-Z]___' $F; then
  echo "FAIL  $F still has blanks:"; grep -n '___[A-Z]___' $F | sed 's/^/      line /'; exit 1
fi
make -s fpga-hex PROG=dma_print > "$OUT/dma_print_build.log" 2>&1 || { echo "FAIL  BUILD FAILED:"; grep -E "error|warning" -A4 "$OUT/dma_print_build.log" | head -30; exit 2; }
make -s fpga-sim PROG=dma_print ARGS="+ms=10" > "$OUT/dma_print.log" 2>&1
python3 - "$OUT/dma_print.log" <<'PY'
import re, sys
fails, n = 0, 0
def check(ok, what, detail=""):
    global fails, n
    n += 1; fails += not ok
    print(("PASS  " if ok else "FAIL  ") + what + ("" if ok or not detail else "\n      " + detail))
log = open(sys.argv[1], errors="replace").read()
if "BOARD:" not in log: print("FAIL  the simulation did not run:\n" + log[-1500:]); sys.exit(2)
text = log.split("BOARD:")[0]
show = "it printed:\n" + "\n".join("        " + x for x in text.splitlines() if x.strip() and not x.startswith("board sim"))
want = "DMA prints this line while the CPU counts."
check(want in text, "the text from DMA arrives complete", show + "\n      nothing or only a part: DMA_RAM, DMA_DEV, DMA_COUNT? Or print() before DONE?")
m = re.search(r"bytes: *(\d+) +clocks: *(\d+) +loops: *(\d+)", text)
check(bool(m), "and then the line:  bytes: .. clocks: .. loops: ..", show + "\n      if it hangs here: does the handler set done? IRQ_DMA enabled in INTC_ENABLE?")
b, c, l = map(int, m.groups()) if m else (0, 0, 0)
check(b == len(want) + 1, f"it sent {b} bytes: the text and its newline, without the 0 at the end", "want %d" % (len(want) + 1))
check(150000 < c < 200000, f"it took {c} clocks: {c / b if b else 0:.0f} per byte (the UART needs 4340)", "want about 182000: t0 before dma_send, and the end after the loop")
check(l > 5000, f"the CPU counted to {l} in this time: it was free", "loops++ while done is 0")
print()
print(f"ALL PASS ({n} checks)" if not fails else f"{fails} of {n} checks FAILED")
sys.exit(1 if fails else 0)
PY
