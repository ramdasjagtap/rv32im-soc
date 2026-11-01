#!/usr/bin/env python3
"""pipe_stats.py - benchmark statistics for the pipelined CPU.

The instruction stream of a program (instruction count, mix, branches taken)
is a property of the program: it is the same on every correct CPU. It is
measured once on the single-cycle reference (.test/tb.v +bench, written to
--ref-stats). This script adds what the pipeline changes, the clock cycles:

  1. run the program on the reference with .test/tb_compare.v (-DREF):
     final registers + data memory, and the address of the final "j ." (halt_pc)
  2. run it on the pipelined CPU with .test/tb_compare.v: final registers +
     data memory, and the cycle in which it entered the halt loop for good
  3. write --out in the same key=value format as tb.v +bench, with
       cycles = pipelined cycles (+4: the halt jump still passes ID..WB)
       check  = PASS only if the reference result check passed AND all 31
                registers and data memory are identical on both CPUs.
"""
import argparse
import re
import subprocess
import sys


def kv(path):
    d = {}
    with open(path) as f:
        for line in f:
            if "=" in line:
                k, v = line.rstrip("\n").split("=", 1)
                d[k] = v
    return d


def run(vvp, sim, hexfile, cycles, extra=()):
    cmd = [vvp, "-n", sim, f"+hex={hexfile}", f"+cycles={cycles}", *extra]
    out = subprocess.run(cmd, capture_output=True, text=True, check=True).stdout
    state = [l for l in out.splitlines() if re.match(r"^(x\d+|mem\[)", l)]
    cyc = re.search(r"^cycles = (-?\d+)", out, re.M)
    hpc = re.search(r"^halt_pc = ([0-9a-fA-F]+)", out, re.M)
    return state, int(cyc.group(1)) if cyc else -1, hpc.group(1) if hpc else None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--hex", required=True)
    ap.add_argument("--ref-stats", required=True)
    ap.add_argument("--cmp-ref", required=True)
    ap.add_argument("--cmp-dut", required=True)
    ap.add_argument("--vvp", default="vvp")
    ap.add_argument("--max-cycles", type=int, default=1000000)
    ap.add_argument("--out", required=True)
    ap.add_argument("--log", required=True)
    a = ap.parse_args()

    ref = kv(a.ref_stats)
    ref_state, ref_cycles, halt_pc = run(a.vvp, a.cmp_ref, a.hex, a.max_cycles)
    if halt_pc is None or ref_cycles < 0:
        sys.exit(f"pipe_stats: the reference did not halt on {a.hex}")
    budget = min(a.max_cycles, 3 * ref_cycles + 200)        # enough for CPI up to 3
    dut_state, dut_cycles, _ = run(a.vvp, a.cmp_dut, a.hex, budget, [f"+haltpc={halt_pc}"])

    halted = dut_cycles >= 0
    cycles = dut_cycles + 4 if halted else budget
    same = dut_state == ref_state
    ref_ok = ref.get("check", "NONE") in ("PASS", "NONE")
    check = "PASS" if (halted and same and ref_ok) else "FAIL"
    instret = int(ref["instret"])

    out = dict(ref)
    out["halted"] = "1" if halted else "0"
    out["cycles"] = str(cycles)
    out["single_cycle_cycles"] = ref.get("cycles", "")
    out["state_match"] = "1" if same else "0"
    out["check"] = check
    with open(a.out, "w") as f:
        for k, v in out.items():
            f.write(f"{k}={v}\n")

    diff = [f"  {r:<28} {d}" for r, d in zip(ref_state, dut_state) if r != d]
    if len(ref_state) != len(dut_state):
        diff.append(f"  ({len(ref_state)} vs {len(dut_state)} non-zero state lines)")
    with open(a.log, "w") as f:
        f.write(f"Benchmark {ref.get('program', '?')} ({a.hex}) on the pipelined CPU\n")
        f.write(f"  instructions retired : {instret}  (single-cycle reference)\n")
        f.write(f"  pipelined cycles     : {cycles}" + ("" if halted else "  (did NOT halt)") + "\n")
        f.write(f"  CPI                  : {cycles / instret:.3f}\n")
        f.write(f"  reference check      : {ref.get('check', 'NONE')}\n")
        f.write(f"  registers + memory   : {'identical to the single-cycle CPU' if same else 'DIFFERENT'}\n")
        if diff:
            f.write("  first differences (single-cycle, pipelined):\n" + "\n".join(diff[:20]) + "\n")
        f.write(f"  result               : {check}\n")
        f.write(f"  (reference run details: {a.ref_stats.replace('.stats', '.log')})\n")


if __name__ == "__main__":
    main()
