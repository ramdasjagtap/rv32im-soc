#!/usr/bin/env python3
"""report.py - combine simulation and synthesis results into one benchmark report.

Inputs (all under --logs, produced by `make bench-sim` and `make syn`):
  sim/<prog>.stats              cycles, instret, instruction mix  (tb.v +bench)
  vivado/vivado_summary.txt     Fmax / critical path  (+ utilization, power .rpt)
  quartus/quartus_summary.txt   Fmax / critical path  (+ fit / pow summaries)
  yosys/yosys_area.rpt          sky130 area           (+ yosys.log for ABC delay)

Outputs:
  benchmark_report.txt   human-readable report (also printed)
  benchmark_report.json  every number in machine-readable form
  history.csv            one line appended per run, to track changes over time
  --readme FILE          regenerates the <!-- BENCH:START --> ... <!-- BENCH:END -->
                         section of FILE (the results table in bench/README.md)
  --compare JSON         a benchmark_report.json of another CPU (e.g. the frozen
                         single-cycle results): adds a side-by-side comparison

Metric definitions (--stages S: 1 = single-cycle, 5 = 5-stage pipeline):
  Instruction count IC  instructions retired (from simulation)
  CPI = cycles / IC,  IPC = 1 / CPI
  Tmin (minimum clock period) = critical path delay;  Fmax = 1 / Tmin
  Latency      = cycles one instruction spends in the CPU x Tclk  (= S x Tmin)
  Time/instr   = CPI x Tmin  (average time between finished instructions)
  Throughput   = IPC x Fmax instructions per second;  MIPS = that / 1e6
  Exec time    = IC x CPI x Tclk  (the "iron law")
  Energy/instr = P / (IPC x f)
"""
import argparse
import csv
import datetime
import json
import os
import re
import sys

CLASS_ORDER = ["ALU_R", "ALU_I", "LOAD", "STORE", "BRANCH", "JUMP", "UPPER", "OTHER"]


# -----------------------------------------------------------------------------
# Small helpers
# -----------------------------------------------------------------------------
def read_kv(path):
    """key=value file -> dict (values converted to float where possible)."""
    d = {}
    with open(path) as f:
        for line in f:
            if "=" in line:
                k, v = line.rstrip("\n").split("=", 1)
                d[k.strip()] = to_num(v.strip())
    return d


def to_num(s):
    try:
        return int(s)
    except ValueError:
        try:
            return float(s)
        except ValueError:
            return s


def num(s):
    """'1,234' / '12.5' -> number."""
    return to_num(s.replace(",", "").strip())


def read(path):
    with open(path, errors="replace") as f:
        return f.read()


def fmt(v, spec=".2f", none="n/a"):
    return none if v is None else format(v, spec)


def fmt_w(w):
    """Watts -> 'x.xxx mW' or 'x.xxx uW'."""
    return f"{w * 1e3:.3f} mW" if w >= 1e-3 else f"{w * 1e6:.3f} uW"


def table(rows, header, align=None):
    """Plain-text table; rows are lists of strings."""
    widths = [max(len(str(r[i])) for r in [header] + rows) for i in range(len(header))]
    align = align or ["<"] + [">"] * (len(header) - 1)
    def line(r):
        return "  ".join(format(str(c), a + str(w)) for c, a, w in zip(r, align, widths)).rstrip()
    sep = "  ".join("-" * w for w in widths)
    return "\n".join([line(header), sep] + [line(r) for r in rows])


# -----------------------------------------------------------------------------
# Critical path breakdown: map netlist names to CPU stages
# -----------------------------------------------------------------------------
# Ordered: first match wins.  Names are normalised to "a/b/c" (Quartus uses
# "riscv:dut|datapath:dp|..." which becomes "dut/dp/...").
STAGES = [
    ("dut/dp/pcreg",       "PC register"),
    ("imem_u",             "instruction memory"),
    ("dut/c/md",           "main decoder"),
    ("dut/c/ad",           "ALU decoder"),
    ("dut/c",              "controller (branch/PCSrc)"),
    ("dut/hu",             "hazard unit"),
    ("dut/bu",             "branch unit"),
    ("dut/regE_ctrl",      "ID/EX register"),
    ("dut/regM_ctrl",      "EX/MEM register"),
    ("dut/regW_ctrl",      "MEM/WB register"),
    ("dut/dp/regD",        "IF/ID register"),
    ("dut/dp/regE",        "ID/EX register"),
    ("dut/dp/regM",        "EX/MEM register"),
    ("dut/dp/regW",        "MEM/WB register"),
    ("dut/dp/famux",       "forwarding mux"),
    ("dut/dp/fbmux",       "forwarding mux"),
    ("dut/dp/rf",          "register file"),
    ("dut/dp/ext",         "immediate extend"),
    ("dut/dp/srcbmux",     "SrcB mux"),
    ("dut/dp/alu_inst",    "ALU"),
    ("dmem_u",             "data memory"),
    ("dut/dp/pcadd4",      "PC+4 adder"),
    ("dut/dp/pctargetadd", "PC target adder"),
    ("dut/dp/pcmux",       "PC mux"),
    ("dut/dp",             "datapath muxes (Result/PCNext)"),
    ("dut",                "core (other)"),
]


def stage_of(name):
    n = re.sub(r"\b[\w$\\]+:(\w+)", r"\1", name.replace("|", "/"))  # riscv:dut -> dut
    for prefix, stage in STAGES:
        if n == prefix or n.startswith(prefix + "/") or n.startswith(prefix + "_") \
                or n.startswith(prefix + "["):
            return stage
    return "other"


def group_stages(elems):
    """[(name, incr_ns)] -> [(stage, ns)] merging consecutive equal stages."""
    out = []
    for name, d in elems:
        s = stage_of(name)
        if out and out[-1][0] == s:
            out[-1][1] += d
        else:
            out.append([s, d])
    return [(s, d) for s, d in out]


# -----------------------------------------------------------------------------
# Simulation
# -----------------------------------------------------------------------------
def load_sim(logs, progs):
    res = []
    for p in progs:
        path = os.path.join(logs, "sim", p + ".stats")
        if not os.path.exists(path):
            print(f"report: missing {path} (run make bench-sim)", file=sys.stderr)
            continue
        d = read_kv(path)
        d["cpi"] = d["cycles"] / d["instret"] if d.get("instret") else None
        d["ipc"] = d["instret"] / d["cycles"] if d.get("cycles") else None
        res.append(d)
    return res


# -----------------------------------------------------------------------------
# Vivado
# -----------------------------------------------------------------------------
def load_vivado(logs):
    d = os.path.join(logs, "vivado")
    s = os.path.join(d, "vivado_summary.txt")
    if not os.path.exists(s):
        return None
    r = {"name": "Vivado", "target": None, "summary": read_kv(s)}
    sm = r["summary"]
    r["target"] = f"Xilinx {sm['part']} (Artix-7), post-route, out-of-context"
    r["fmax_mhz"] = float(sm["fmax_mhz"])
    r["tmin_ns"] = float(sm["tmin_ns"])
    r["wns_ns"] = float(sm["wns_ns"])
    r["clk_period_ns"] = float(sm["clk_period_ns"])
    r["crit"] = {
        "start": sm.get("crit_start"), "end": sm.get("crit_end"),
        "datapath_ns": sm.get("crit_datapath_ns"), "logic_levels": sm.get("crit_logic_levels"),
    }

    # Utilization
    area = {}
    up = os.path.join(d, "vivado_utilization.rpt")
    if os.path.exists(up):
        txt = read(up)
        for key in ["Slice LUTs", "LUT as Logic", "LUT as Memory", "Slice Registers",
                    "F7 Muxes", "F8 Muxes", "Slice", "Block RAM Tile", "DSPs"]:
            m = re.search(r"^\|\s*" + re.escape(key) + r"\*?\s*\|\s*([\d.]+)\s*\|"
                          r"(?:[^|]*\|){2}\s*([\d.]+)\s*\|\s*([<\d.]+)\s*\|", txt, re.M)
            if m:
                area[key] = {"used": num(m.group(1)), "avail": num(m.group(2)),
                             "util_pct": m.group(3)}
    r["area"] = area

    # Per-instance utilization
    hier = []
    hp = os.path.join(d, "vivado_utilization_hier.rpt")
    if os.path.exists(hp):
        lines = read(hp).splitlines()
        i0 = next((i for i, l in enumerate(lines) if l.startswith("| Instance")), None)
        rows = [l for l in lines[i0:] if l.startswith("|")] if i0 is not None else []
        if rows:
            hdr = [c.strip() for c in rows[0].strip("|").split("|")]
            for l in rows[1:]:
                c = [x.strip() for x in l.strip("|").split("|")]
                if len(c) == len(hdr):
                    hier.append(dict(zip(hdr, c)))
    r["area_hier"] = hier

    # Power
    pw = {}
    pp = os.path.join(d, "vivado_power.rpt")
    if os.path.exists(pp):
        txt = read(pp)
        for key, name in [("Total On-Chip Power (W)", "total_w"), ("Dynamic (W)", "dynamic_w"),
                          ("Device Static (W)", "static_w"), ("Confidence Level", "confidence")]:
            m = re.search(r"^\|\s*" + re.escape(key) + r"\s*\|\s*([^|]+?)\s*\|", txt, re.M)
            if m:
                pw[name] = to_num(m.group(1))
    r["power"] = pw
    r["power_note"] = "vectorless, default toggle rate"

    r["crit"]["breakdown"] = vivado_breakdown(os.path.join(d, "vivado_critical_paths.rpt"))
    return r


def mem_stage(name):
    """Stage of a memory cell, recognised by the RTL array name."""
    for pat, stage in [("instr_ram", "instruction memory"),
                       ("reg_file_arr", "register file"),
                       ("dmem_arr", "data memory"), ("dmem_u", "data memory")]:
        if pat in name:
            return stage
    return None


def merge(elems):
    """[(stage, ns)] -> merged consecutive equal stages."""
    out = []
    for st, d in elems:
        if out and out[-1][0] == st:
            out[-1][1] += d
        else:
            out.append([st, d])
    return [(st, d) for st, d in out]


def vivado_breakdown(path):
    """Worst path: [(stage, ns)] with cell delays per stage and routing as one line.

    Vivado's default synthesis (-flatten_hierarchy rebuilt) moves logic between
    instances, so cells are classified by memory name and cell type, not by
    instance name.
    """
    if not os.path.exists(path):
        return []
    lines = read(path).splitlines()
    try:
        start = next(i for i, l in enumerate(lines) if "Incr(ns)" in l and "Path(ns)" in l)
    except StopIteration:
        return []
    # launch clock + data path lie between the 1st and 2nd dashed separators
    # after the header, the setup time of the capturing register after the 2nd
    seps = [i for i in range(start, len(lines)) if re.match(r"^\s+-{20,}", lines[i])]
    if len(seps) < 2:
        return []
    elems, route = [], 0.0
    body = lines[seps[0] + 1:seps[1]]
    for i, l in enumerate(body):
        # "  SLICE  LUT6 (Prop_lut6_I5_O)  0.124  4.074 r  imem_u/x/O" (delays may wrap
        # onto the next line for long cell names)
        m = re.search(r"(\w+) \((Prop_\w+)\)\s*(?:(-?\d+\.\d+)\s+(-?\d+\.\d+)\s+[rf]\s+(\S+))?\s*$", l)
        if m:
            cell, arc = m.group(1), m.group(2)
            if m.group(3) is None and i + 1 < len(body):
                m2 = re.search(r"(-?\d+\.\d+)\s+(-?\d+\.\d+)\s+[rf]\s+(\S+)", body[i + 1])
                incr, name = float(m2.group(1)), m2.group(3)
            else:
                incr, name = float(m.group(3)), m.group(5)
            st = mem_stage(name)
            if st is None:
                if arc.endswith("C_Q"):
                    st = "PC register clock-to-Q" if "pcreg" in name else "register clock-to-Q"
                elif cell.startswith("CARRY"):
                    st = "logic: carry chain (adder/compare)"
                else:
                    st = "logic: LUT/MUXF (decode, ALU, muxes)"
            elems.append((st, incr))
            continue
        m = re.search(r"net \(fo=\d+, \w+\)\s+(-?\d+\.\d+)", l)
        if m:
            route += float(m.group(1))
    out = merge(elems)
    out.append(("routing (all wires)", route))
    req = lines[seps[1]:seps[1] + 15]
    for i, l in enumerate(req):
        # the delay may wrap onto the next line for long cell names
        m = re.search(r"\(Setup_\w+\)\s+(-?\d+\.\d+)", l) or \
            (re.search(r"\(Setup_\w+\)\s*$", l) and i + 1 < len(req) and
             re.match(r"\s+(-?\d+\.\d+)", req[i + 1]))
        if m:
            out.append(("register setup", float(m.group(1))))
            break
    return out


# -----------------------------------------------------------------------------
# Quartus
# -----------------------------------------------------------------------------
def load_quartus(logs):
    d = os.path.join(logs, "quartus")
    s = os.path.join(d, "quartus_summary.txt")
    if not os.path.exists(s):
        return None
    sm = read_kv(s)
    r = {"name": "Quartus", "summary": sm,
         "target": f"Intel {sm['device']} ({sm['family']}), {sm.get('corner', 'slow model')}"}
    fmax = sm.get("restricted_fmax_mhz") or sm.get("fmax_mhz")
    r["fmax_mhz"] = float(fmax) if fmax not in (None, "") else None
    r["tmin_ns"] = 1000.0 / r["fmax_mhz"] if r["fmax_mhz"] else None
    r["wns_ns"] = float(sm["wns_ns"])
    r["clk_period_ns"] = float(sm["clk_period_ns"])
    r["crit"] = {"start": sm.get("crit_start"), "end": sm.get("crit_end"),
                 "datapath_ns": sm.get("crit_datapath_ns"), "logic_levels": None}

    area = {}
    fp = os.path.join(d, "quartus_fit.summary")
    if os.path.exists(fp):
        txt = read(fp)
        for key in ["Total logic elements", "Total combinational functions",
                    "Dedicated logic registers", "Total registers", "Total memory bits",
                    "Embedded Multiplier 9-bit elements"]:
            m = re.search(r"^\s*" + re.escape(key) + r"\s*:\s*([\d,]+)(?:\s*/\s*([\d,]+)\s*\(\s*([<\d]+)\s*%\s*\))?",
                          txt, re.M)
            if m:
                area[key] = {"used": num(m.group(1)),
                             "avail": num(m.group(2)) if m.group(2) else None,
                             "util_pct": m.group(3)}
    r["area"] = area

    pw = {}
    pp = os.path.join(d, "quartus_pow.summary")
    if os.path.exists(pp):
        txt = read(pp)
        for key, name in [("Total Thermal Power Dissipation", "total_w"),
                          ("Core Dynamic Thermal Power Dissipation", "dynamic_w"),
                          ("Core Static Thermal Power Dissipation", "static_w"),
                          ("I/O Thermal Power Dissipation", "io_w")]:
            m = re.search(re.escape(key) + r"\s*:\s*([\d.,]+)\s*mW", txt)
            if m:
                pw[name] = num(m.group(1)) / 1000.0
        m = re.search(r"Power Estimation Confidence\s*:\s*(.*)", txt)
        if m:
            pw["confidence"] = m.group(1).strip()
    # Static here is core static only; fold I/O into static (it does not scale with f)
    if "io_w" in pw and "static_w" in pw:
        pw["static_w"] += pw["io_w"]
    r["power"] = pw
    r["power_note"] = "vectorless, default toggle rate"
    r["crit"]["breakdown"] = quartus_breakdown(os.path.join(d, "quartus_critical_paths.rpt"))
    return r


def quartus_breakdown(path):
    """Worst path: [(stage, ns)] with cell delays per stage (by the RTL instance
    name Quartus keeps) and routing (IC) as one line."""
    if not os.path.exists(path):
        return []
    elems, route, setup, table, in_data = [], 0.0, None, None, False
    for l in read(path).splitlines():
        if "; Data Arrival Path" in l:
            if table is not None:          # only the first (worst) path
                break
            table = "arrival"
            continue
        if "; Data Required Path" in l:
            table = "required"
            continue
        c = [x.strip() for x in l.strip().strip(";").split(";")]
        if table is None or len(c) < 7 or not re.match(r"-?\d", c[1]):
            continue
        incr, typ, elem = float(c[1]), c[3], c[6]
        if table == "arrival":
            if elem == "data path":
                in_data = True
            elif in_data:
                if typ == "IC":
                    route += incr
                elif typ == "uTco":
                    elems.append(("register clock-to-Q", incr))
                elif typ in ("CELL", ""):
                    elems.append((mem_stage(elem) or stage_of(elem), incr))
        elif table == "required" and typ == "uTsu":
            setup = incr
            break
    out = merge(elems)
    out.append(("routing (all wires)", route))
    if setup is not None:
        out.append(("register setup", setup))
    return out


# -----------------------------------------------------------------------------
# Yosys / sky130
# -----------------------------------------------------------------------------
def load_yosys(logs, lib, tcq, tsu):
    d = os.path.join(logs, "yosys")
    ap = os.path.join(d, "yosys_area.rpt")
    if not os.path.exists(ap):
        return None
    txt = read(ap)
    r = {"name": "Yosys", "target": "sky130_fd_sc_hd (tt 25C 1.8V), logic synthesis + ABC delay"}
    m = re.search(r"Chip area for (?:top )?module '\\?soc_top':\s*([\d.]+)", txt)
    cells = {}
    for cm in re.finditer(r"^\s+(sky130_fd_sc_hd__\w+)\s+(\d+)\s*$", txt, re.M):
        cells[cm.group(1)] = int(cm.group(2))
    ncell = re.findall(r"Number of cells:\s*(\d+)", txt)
    flops = sum(n for c, n in cells.items() if re.search(r"__(e|s)?df|__dl", c))
    r["area"] = {
        "Chip area (um^2)": {"used": float(m.group(1)) if m else None},
        "Standard cells": {"used": int(ncell[-1]) if ncell else sum(cells.values())},
        "Flip-flops": {"used": flops},
        "Combinational cells": {"used": sum(cells.values()) - flops},
    }
    r["cells"] = cells
    r["area_hier"] = yosys_hier(os.path.join(d, "yosys_area_hier.rpt"))

    # ABC delay of the flattened run = longest flop-to-flop combinational path
    comb, sp, ep, levels = None, None, None, None
    lp = os.path.join(d, "yosys.log")
    if os.path.exists(lp):
        flat = read(lp).split("=== PASS 2: flat ===")[-1]
        ds = re.findall(r"Delay\s*=\s*([\d.]+)\s*ps", flat)
        if ds:
            comb = float(ds[-1]) / 1000.0
        m = re.findall(r"Start-point = \S+ \((.*?)\)\.\s+End-point = \S+ \((.*?)\)\.", flat)
        if m:
            sp, ep = [x.lstrip("\\") for x in m[-1]]
        paths = re.findall(r"ABC: Path\s+(\d+) --", flat)
        if paths:
            levels = int(paths[-1])          # gates on the critical path (path 0 = input)
    r["crit"] = {"start": sp, "end": ep, "datapath_ns": comb,
                 "logic_levels": levels, "breakdown": []}
    if comb is not None:
        r["tmin_ns"] = comb + tcq + tsu
        r["fmax_mhz"] = 1000.0 / r["tmin_ns"]
        r["crit"]["breakdown"] = [("flip-flop clock-to-Q (lib)", tcq),
                                  ("combinational logic (ABC)", comb),
                                  ("flip-flop setup (lib)", tsu)]
    else:
        r["tmin_ns"] = r["fmax_mhz"] = None
    r["wns_ns"] = None
    r["clk_period_ns"] = None

    # Static power: leakage of every cell from the liberty file (dynamic needs STA/activity)
    r["power"] = {}
    if lib and os.path.exists(lib) and cells:
        leak = liberty_leakage(lib, set(cells))
        total_nw = sum(leak.get(c, 0.0) * n for c, n in cells.items())
        r["power"] = {"static_w": total_nw * 1e-9}
    r["power_note"] = "leakage only (no dynamic power without STA + switching activity)"
    return r


def liberty_leakage(lib, wanted):
    """cell -> cell_leakage_power (nW) for the cells in `wanted`."""
    leak, cell = {}, None
    with open(lib, errors="replace") as f:
        for line in f:
            m = re.match(r'\s*cell\s*\(\s*"?([\w]+)"?\s*\)', line)
            if m:
                cell = m.group(1) if m.group(1) in wanted else None
                continue
            if cell and "cell_leakage_power" in line:
                leak[cell] = float(line.split(":")[1].strip(" ;\n"))
                cell = None
    return leak


def yosys_hier(path):
    """Per-module own area and instance counts -> [{module, count, area}]."""
    if not os.path.exists(path):
        return []
    txt = read(path)
    areas = {}
    # parameterised names contain quotes: \$paramod\regfile\DATA_WIDTH=s32'0..0100000
    for m in re.finditer(r"^\s*Chip area for module '(.*)':\s*([\d.]+)\s*$", txt, re.M):
        areas[m.group(1).lstrip("\\")] = float(m.group(2))
    counts = {}
    hm = re.search(r"=== design hierarchy ===\n(.*?)\n\n", txt, re.S)
    if hm:
        for l in hm.group(1).splitlines():
            m = re.match(r"\s+(\S+)\s+(\d+)\s*$", l)
            if m:
                counts[m.group(1).lstrip("\\")] = int(m.group(2))
    rows = []
    for mod, a in areas.items():
        n = counts.get(mod, 1)
        rows.append({"module": mod, "count": n, "area": a, "total": a * n})
    return sorted(rows, key=lambda x: -x["total"])


# -----------------------------------------------------------------------------
# Derived performance numbers
# -----------------------------------------------------------------------------
def derive(t, sim, stages=1):
    """Add latency / throughput / execution time / energy to target t."""
    if not t.get("tmin_ns"):
        return
    tmin, fmax = t["tmin_ns"], t["fmax_mhz"]
    tot_cyc = sum(p["cycles"] for p in sim)
    tot_ins = sum(p["instret"] for p in sim)
    ipc = tot_ins / tot_cyc if tot_cyc else 1.0
    t["perf"] = {
        "latency_ns": tmin * stages,             # cycles one instruction is in flight x Tclk
        "ns_per_instr": tmin / ipc,              # CPI x Tclk
        "throughput_mips": fmax * ipc,
        "exec_time_us": {p["program"]: p["cycles"] * tmin / 1000.0 for p in sim},
        "total_exec_time_us": tot_cyc * tmin / 1000.0,
    }
    pw = t.get("power", {})
    if "dynamic_w" in pw and "static_w" in pw and t.get("clk_period_ns"):
        f_con = 1000.0 / t["clk_period_ns"]
        # Dynamic power scales linearly with f; static does not
        p_fmax = pw["static_w"] + pw["dynamic_w"] * fmax / f_con
        t["perf"]["power_at_fmax_w"] = p_fmax
        t["perf"]["power_at_constraint_w"] = pw["static_w"] + pw["dynamic_w"]
        t["perf"]["energy_per_instr_nj"] = p_fmax / (fmax * 1e6 * ipc) * 1e9
        t["perf"]["mips_per_watt"] = fmax * ipc / p_fmax
        t["perf"]["energy_total_uj"] = t["perf"]["energy_per_instr_nj"] * tot_ins / 1000.0


# -----------------------------------------------------------------------------
# Report
# -----------------------------------------------------------------------------
def render(args, sim, targets):
    out = []
    w = out.append
    now = datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    bar = "=" * 78
    w(bar)
    w(f" RV32I {args.cpu_name} CPU - benchmark report")
    w(f" {now}   clock constraint {args.clk_period_ns} ns   imem for synthesis: {args.syn_imem}")
    w(bar)

    # ---- 1. Workload ----
    if args.stages == 1:
        w("\n1. WORKLOAD (simulation, Icarus Verilog, tb.v +bench)\n")
    else:
        w("\n1. WORKLOAD (simulation, Icarus Verilog: tb.v +bench on the single-cycle reference")
        w("   for the instruction stream, tb_compare.v on this CPU for the cycles)\n")
    rows = []
    for p in sim:
        br = p.get("branch_taken", 0) + p.get("branch_not_taken", 0)
        rows.append([p["program"], f"{p['instret']:,}", f"{p['cycles']:,}",
                     fmt(p["cpi"], ".3f"), fmt(p["ipc"], ".3f"),
                     f"{100.0 * p.get('branch_taken', 0) / br:.0f}%" if br else "-",
                     p.get("check", "?")])
    tc = sum(p["cycles"] for p in sim)
    ti = sum(p["instret"] for p in sim)
    if sim:
        rows.append(["TOTAL", f"{ti:,}", f"{tc:,}", fmt(tc / ti, ".3f"), fmt(ti / tc, ".3f"), "", ""])
    w(table(rows, ["program", "instr count", "cycles", "CPI", "IPC", "br taken", "result"]))
    if args.stages == 1:
        w("\n  CPI = 1 by construction: every instruction (load, branch, jump ...) completes in")
        w("  the one clock cycle it is fetched in, so cycles = instructions retired.")
    else:
        w(f"\n  {args.stages}-stage pipeline: one instruction can finish per cycle, but a taken branch")
        w("  or a jump flushes the 2 instructions fetched behind it (2 cycles) and a load")
        w("  followed by a use stalls 1 cycle, so CPI > 1. 'result' = PASS only if the")
        w("  program's result check passed and all 31 registers and data memory are identical")
        w("  to the single-cycle reference.")

    # Instruction mix (dynamic, all programs)
    w("\n  Dynamic instruction mix (% of instructions executed):\n")
    hdr = ["class"] + [p["program"] for p in sim] + ["all"]
    rows = []
    for c in CLASS_ORDER:
        vals = [p.get("class." + c, 0) for p in sim]
        if any(vals):
            rows.append([c] + [f"{100.0 * v / p['instret']:.1f}" for v, p in zip(vals, sim)]
                        + [f"{100.0 * sum(vals) / ti:.1f}"])
    w(table(rows, hdr))

    # ---- 2. Implementation ----
    w("\n\n2. IMPLEMENTATION (timing, area, power)\n")
    for t in targets:
        w(f"  [{t['name']}] {t['target']}")
        if t.get("fmax_mhz"):
            met = ""
            if t.get("wns_ns") is not None:
                met = (f"   (WNS at {t['clk_period_ns']} ns: {t['wns_ns']:+.3f} ns, "
                       f"{'MET' if t['wns_ns'] >= 0 else 'NOT met'})")
            w(f"    Fmax / min clock period : {t['fmax_mhz']:.2f} MHz / {t['tmin_ns']:.3f} ns{met}")
        else:
            w("    Fmax                    : n/a")
        c = t.get("crit", {})
        if c.get("start"):
            w(f"    Critical path           : {c['start']}")
            w(f"                         -> {c['end']}")
        if c.get("datapath_ns") not in (None, ""):
            lv = f", {c['logic_levels']} logic levels" if c.get("logic_levels") else ""
            w(f"    Data path delay         : {float(c['datapath_ns']):.3f} ns{lv}")
        if c.get("breakdown"):
            w("    Critical path by stage (ns, in path order; routing summed separately):")
            for s, d in c["breakdown"]:
                w(f"        {s:<34} {d:7.3f}")
        w("    Area:")
        for k, v in t.get("area", {}).items():
            if v.get("used") is None:
                continue
            u = f"{v['used']:,}" if isinstance(v["used"], int) else f"{v['used']:,.1f}"
            extra = f" / {v['avail']:,} ({v['util_pct']}%)" if v.get("avail") else ""
            w(f"        {k:<34} {u}{extra}")
        pw = t.get("power", {})
        if pw:
            w(f"    Power ({t.get('power_note', '')}):")
            for k, label in [("total_w", "total"), ("dynamic_w", "dynamic"), ("static_w", "static")]:
                if k in pw:
                    w(f"        {label:<34} {fmt_w(pw[k])}")
            if "confidence" in pw:
                w(f"        {'confidence':<34} {pw['confidence']}")
        w("")

    # Area breakdown
    for t in targets:
        if t["name"] == "Yosys" and t.get("area_hier"):
            w("  [Yosys] area by module (sky130 um^2, memories mapped to flip-flops):")
            rows = [[h["module"].split("\\")[1] if h["module"].startswith("$paramod")
                     else h["module"], str(h["count"]),
                     f"{h['total']:,.0f}"] for h in t["area_hier"]]
            w("    " + table(rows, ["module", "inst", "area um^2"]).replace("\n", "\n    "))
            core = sum(h["total"] for h in t["area_hier"] if h["module"] not in ("imem_load", "imem", "dmem"))
            w(f"    CPU core without imem/dmem: {core:,.0f} um^2 ({core / 1e6:.4f} mm^2)")
            w("")
        if t["name"] == "Vivado" and t.get("area_hier"):
            keys = [k for k in ["Instance", "Total LUTs", "Logic LUTs", "LUTRAMs", "FFs"]
                    if k in t["area_hier"][0]]
            rows = [[h[k] for k in keys] for h in t["area_hier"]]
            w("  [Vivado] utilization by instance:")
            if t["summary"].get("flatten_hierarchy", "rebuilt") != "none":
                w("    (synthesized with -flatten_hierarchy rebuilt: logic is moved across")
                w("     instances, so this split is approximate; use VIVADO_FLATTEN=none)")
            w("    " + table(rows, keys).replace("\n", "\n    "))
            w("")

    # ---- 3. Performance ----
    w(f"\n3. PERFORMANCE at Fmax (latency = {args.stages} cycle{'s' if args.stages > 1 else ''} x Tclk, "
      "time/instr = CPI x Tclk, throughput = IPC x Fmax)\n")
    good = [t for t in targets if t.get("perf")]
    rows = []
    for t in good:
        p = t["perf"]
        rows.append([t["name"], fmt(t["fmax_mhz"]), fmt(t["tmin_ns"], ".3f"),
                     fmt(p["latency_ns"], ".3f"), fmt(p.get("ns_per_instr"), ".3f"),
                     fmt(p["throughput_mips"]),
                     fmt(p.get("power_at_fmax_w", None) and p["power_at_fmax_w"] * 1000, ".2f"),
                     fmt(p.get("energy_per_instr_nj"), ".3f"),
                     fmt(p.get("mips_per_watt"), ".0f")])
    if rows:
        w(table(rows, ["target", "Fmax MHz", "Tclk ns", "latency ns", "ns/instr", "MIPS",
                       "P@Fmax mW", "nJ/instr", "MIPS/W"]))
    w("\n  Execution time per program (= cycles x Tclk):\n")
    rows = []
    for p in sim:
        rows.append([p["program"], f"{p['cycles']:,}"] +
                    [f"{t['perf']['exec_time_us'][p['program']]:.3f}" for t in good])
    if sim and good:
        rows.append(["TOTAL", f"{tc:,}"] + [f"{t['perf']['total_exec_time_us']:.3f}" for t in good])
    w(table(rows, ["program", "cycles"] + [f"{t['name']} us" for t in good]))

    cmp_rows = compare_rows(sim, targets, args, md=False)
    if cmp_rows:
        w(f"\n4. COMPARISON: {args.compare_name} CPU vs this CPU (same programs, tools and settings)\n")
        w(table(cmp_rows, ["metric", args.compare_name, args.cpu_name, "change"]))

    w("\n  Notes")
    w("  - FPGA power is a vectorless estimate (default toggle rate); dynamic power is")
    w("    scaled linearly from the constraint frequency to Fmax.")
    w("  - Yosys/sky130: Tclk = ABC combinational delay + flip-flop clock-to-Q + setup")
    w(f"    ({args.asic_tcq_ns} + {args.asic_tsu_ns} ns), no wires/placement; memories are flip-flops.")
    w(bar)
    return "\n".join(out) + "\n", now


# -----------------------------------------------------------------------------
# README results section
# -----------------------------------------------------------------------------
README_START = "<!-- BENCH:START"
README_END = "<!-- BENCH:END -->"

STAGE_SHORT = {
    "logic: LUT/MUXF (decode, ALU, muxes)": "logic",
    "logic: carry chain (adder/compare)": "carry chain",
    "datapath muxes (Result/PCNext)": "Result/PCNext mux",
}
STAGE_SKIP = {"routing (all wires)", "register setup", "register clock-to-Q",
              "PC register clock-to-Q", "flip-flop clock-to-Q (lib)",
              "combinational logic (ABC)", "flip-flop setup (lib)"}


def core_area_um2(t):
    """sky130 area of the core without imem/dmem."""
    return sum(h["total"] for h in t.get("area_hier", [])
               if h["module"] not in ("imem_load", "imem", "dmem"))


def area_md(t):
    a = t.get("area", {})
    used = lambda k: a.get(k, {}).get("used")
    if t["name"] == "Vivado":
        return (f"{used('Slice LUTs'):,} LUTs ({used('LUT as Memory'):,} as RAM), "
                f"{used('Slice Registers'):,} FFs")
    if t["name"] == "Quartus":
        bits = used("Total memory bits") or 0
        return (f"{used('Total logic elements'):,} LEs, {used('Total registers'):,} regs, "
                f"{bits / 1024:.0f} kbit RAM")
    if t["name"] == "Yosys":
        return f"{core_area_um2(t) / 1e6:.3f} mm² core²"
    return "n/a"


def crit_md(t):
    """One line describing the critical path of target t."""
    c = t.get("crit", {})
    stages = []
    for s, _ in c.get("breakdown", []):
        if s in STAGE_SKIP:
            continue
        s = STAGE_SHORT.get(s, s)
        if not stages or stages[-1] != s:
            stages.append(s)
    if stages and not all(st.startswith("logic") for st in stages):
        line = " → ".join(stages)
    elif c.get("start"):
        line = f"`{c['start']}` → `{c['end']}`"
    else:
        return None
    route = dict(c.get("breakdown", [])).get("routing (all wires)")
    if route is not None and c.get("datapath_ns"):
        line += f" (routing is {100 * route / float(c['datapath_ns']):.0f}% of the delay)"
    elif c.get("logic_levels"):
        line += f" ({c['logic_levels']} gates, no wire delay)"
    return line


def load_compare(args):
    """The other CPU's benchmark_report.json, or None."""
    if not args.compare or not os.path.exists(args.compare):
        return None
    with open(args.compare) as f:
        return json.load(f)


def faster_slower(speedup):
    """2.0 -> '2.00x faster', 0.8 -> '1.25x slower'."""
    return f"{speedup:.2f}x faster" if speedup >= 1 else f"{1 / speedup:.2f}x slower"


def compare_rows(sim, targets, args, md=True):
    """Rows [metric, other CPU, this CPU, change] for the comparison table."""
    other = load_compare(args)
    if not other or not sim:
        return []
    b = lambda x: f"**{x}**" if md else x
    rows = []
    o_sim = other.get("sim", [])
    o_ins = sum(p["instret"] for p in o_sim)
    o_cyc = sum(p["cycles"] for p in o_sim)
    ins = sum(p["instret"] for p in sim)
    cyc = sum(p["cycles"] for p in sim)
    if o_ins and ins:
        rows.append(["Instructions (all programs)", f"{o_ins:,}", f"{ins:,}",
                     "same programs" if o_ins == ins else f"{ins / o_ins:.2f}x"])
        rows.append(["Clock cycles", f"{o_cyc:,}", f"{cyc:,}", f"{cyc / o_cyc:.2f}x"])
        rows.append(["CPI", f"{o_cyc / o_ins:.3f}", f"{cyc / ins:.3f}",
                     f"{(cyc / ins) / (o_cyc / o_ins):.2f}x"])
    o_by = {t["name"]: t for t in other.get("targets", []) if t.get("perf")}
    for t in targets:
        o = o_by.get(t["name"])
        if not o or not t.get("perf"):
            continue
        sm = t.get("summary", {})
        dev = {"Vivado": sm.get("part", ""), "Quartus": sm.get("device", ""),
               "Yosys": "sky130 HD (no wires)"}.get(t["name"], "")
        tag = f"{t['name']} {dev}".strip()
        op, tp = o["perf"], t["perf"]
        rows.append([b(f"{tag}: Fmax"), f"{o['fmax_mhz']:.1f} MHz", f"{t['fmax_mhz']:.1f} MHz",
                     b(f"{t['fmax_mhz'] / o['fmax_mhz']:.2f}x")])
        rows.append([f"{tag}: latency of one instruction",
                     f"{op['latency_ns']:.1f} ns" if "latency_ns" in op else "n/a",
                     f"{tp['latency_ns']:.1f} ns",
                     f"{tp['latency_ns'] / op['latency_ns']:.2f}x" if op.get("latency_ns") else ""])
        rows.append([f"{tag}: throughput", f"{op['throughput_mips']:.1f} MIPS",
                     f"{tp['throughput_mips']:.1f} MIPS",
                     f"{tp['throughput_mips'] / op['throughput_mips']:.2f}x"])
        rows.append([b(f"{tag}: execution time, all programs"),
                     f"{op['total_exec_time_us']:.0f} µs" if md else f"{op['total_exec_time_us']:.0f} us",
                     f"{tp['total_exec_time_us']:.0f} µs" if md else f"{tp['total_exec_time_us']:.0f} us",
                     b(faster_slower(op["total_exec_time_us"] / tp["total_exec_time_us"]))])
        try:
            rows.append([f"{tag}: area", area_md(o), area_md(t), ""])
        except (TypeError, KeyError):
            pass
        if "power_at_fmax_w" in op and "power_at_fmax_w" in tp:
            rows.append([f"{tag}: power at Fmax", f"{op['power_at_fmax_w'] * 1e3:.0f} mW",
                         f"{tp['power_at_fmax_w'] * 1e3:.0f} mW",
                         f"{tp['power_at_fmax_w'] / op['power_at_fmax_w']:.2f}x"])
        if "energy_per_instr_nj" in op and "energy_per_instr_nj" in tp:
            rows.append([f"{tag}: energy per instruction", f"{op['energy_per_instr_nj']:.2f} nJ",
                         f"{tp['energy_per_instr_nj']:.2f} nJ",
                         f"{tp['energy_per_instr_nj'] / op['energy_per_instr_nj']:.2f}x"])
    return rows


def readme_markdown(sim, targets, args, now):
    out = []
    w = out.append
    w(f"Generated {now[:16]} by `make bench` (clock constraint {args.clk_period_ns:g} ns, "
      f"`SYN_IMEM={args.syn_imem}`). Full report: "
      "[`logs/benchmark_report.txt`](logs/benchmark_report.txt).")
    if sim:
        ti = sum(p["instret"] for p in sim)
        tc = sum(p["cycles"] for p in sim)
        fails = [p["program"] for p in sim if p.get("check") == "FAIL"]
        ok = "all results correct" if not fails else f"**WRONG result: {', '.join(fails)}**"
        w("")
        w(f"Workload: {len(sim)} programs ({', '.join(p['program'] for p in sim)}), "
          f"{ti:,} instructions, {tc:,} cycles, **CPI = {tc / ti:.3f}**, {ok}.")
    good = [t for t in targets if t.get("perf")]
    if good:
        dev = {"Vivado": lambda t: t["summary"].get("part", ""),
               "Quartus": lambda t: t["summary"].get("device", ""),
               "Yosys": lambda t: "sky130 HD"}
        hdr = [""] + [f"{t['name']}<br>{dev[t['name']](t)}" for t in good]
        rows = [
            ["Fmax"] + [f"{t['fmax_mhz']:.1f} MHz" + ("¹" if t["name"] == "Yosys" else "")
                        for t in good],
            (["Min clock period = latency"] + [f"{t['tmin_ns']:.1f} ns" for t in good])
            if args.stages == 1 else
            (["Min clock period"] + [f"{t['tmin_ns']:.1f} ns" for t in good]),
            *([] if args.stages == 1 else
              [[f"Latency ({args.stages} cycles)"] + [f"{t['perf']['latency_ns']:.1f} ns" for t in good]]),
            ["Throughput"] + [f"{t['perf']['throughput_mips']:.1f} MIPS" for t in good],
            ["Area"] + [area_md(t) for t in good],
            ["Power at Fmax"] + [f"{t['perf']['power_at_fmax_w'] * 1e3:.0f} mW"
                                 if "power_at_fmax_w" in t["perf"] else "leakage only"
                                 for t in good],
            ["Energy / instruction"] + [f"{t['perf']['energy_per_instr_nj']:.1f} nJ"
                                        if "energy_per_instr_nj" in t["perf"] else "n/a"
                                        for t in good],
            ["Execution time, all programs"] + [f"{t['perf']['total_exec_time_us']:.0f} µs"
                                                for t in good],
        ]
        w("")
        w("| " + " | ".join(hdr) + " |")
        w("|" + "---|" * len(hdr))
        for r in rows:
            w("| " + " | ".join(r) + " |")
        if any(t["name"] == "Yosys" for t in good):
            w("")
            w("¹ Logic synthesis only, with no wires: an optimistic bound. "
              "² Core without imem/dmem. The memories are mapped to flip-flops, where a "
              "real chip would use SRAM macros.")
    lines = [(t["name"], crit_md(t)) for t in targets]
    lines = [(n, l) for n, l in lines if l]
    if lines:
        w("")
        w("Critical path:")
        w("")
        for n, l in lines:
            w(f"* **{n}:** {l}")
    rows = compare_rows(sim, targets, args, md=True)
    if rows:
        other = load_compare(args) or {}
        w("")
        w(f"### {args.compare_name.capitalize()} vs {args.cpu_name}")
        w("")
        w(f"Same programs, tools and settings. The {args.compare_name} results are frozen in "
          f"[`{args.compare}`]({args.compare}) (measured {str(other.get('date', ''))[:16]}).")
        w("")
        w(f"| | {args.compare_name} | {args.cpu_name} | change |")
        w("|---|---|---|---|")
        for r in rows:
            w("| " + " | ".join(r) + " |")
    return "\n".join(out)


def update_readme(path, md):
    """Replace the text between the BENCH markers in README `path` with `md`."""
    txt = read(path)
    a, b = txt.find(README_START), txt.find(README_END)
    if a < 0 or b < a:
        print(f"report: no {README_START} ... {README_END} markers in {path}, not updated",
              file=sys.stderr)
        return False
    a = txt.index("\n", a) + 1                 # keep the start marker line itself
    with open(path, "w") as f:
        f.write(txt[:a] + md + "\n" + txt[b:])
    return True


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--logs", default="logs")
    ap.add_argument("--progs", nargs="+", required=True)
    ap.add_argument("--targets", nargs="*", default=["vivado", "quartus", "yosys"])
    ap.add_argument("--clk-period-ns", type=float, default=10.0)
    ap.add_argument("--syn-imem", default="ram")
    ap.add_argument("--asic-lib", default="")
    ap.add_argument("--asic-tcq-ns", type=float, default=0.30)
    ap.add_argument("--asic-tsu-ns", type=float, default=0.15)
    ap.add_argument("--cpu-name", default="single-cycle")
    ap.add_argument("--stages", type=int, default=1,
                    help="cycles an instruction spends in the CPU (1 = single-cycle)")
    ap.add_argument("--compare", default="", help="benchmark_report.json of another CPU")
    ap.add_argument("--compare-name", default="other")
    ap.add_argument("--readme", default="",
                    help="README whose <!-- BENCH:START/END --> section is regenerated")
    args = ap.parse_args()

    sim = load_sim(args.logs, args.progs)
    targets = []
    for name in args.targets:
        t = {"vivado": lambda: load_vivado(args.logs),
             "quartus": lambda: load_quartus(args.logs),
             "yosys": lambda: load_yosys(args.logs, args.asic_lib,
                                         args.asic_tcq_ns, args.asic_tsu_ns)}[name]()
        if t is None:
            print(f"report: no {name} results in {args.logs}/{name} (run make syn-{name})",
                  file=sys.stderr)
            continue
        derive(t, sim, args.stages)
        targets.append(t)

    text, now = render(args, sim, targets)
    print(text, end="")
    with open(os.path.join(args.logs, "benchmark_report.txt"), "w") as f:
        f.write(text)
    with open(os.path.join(args.logs, "benchmark_report.json"), "w") as f:
        json.dump({"date": now, "config": vars(args), "sim": sim, "targets": targets},
                  f, indent=2, default=str)

    # History: one line per run
    hist = os.path.join(args.logs, "history.csv")
    new = not os.path.exists(hist)
    with open(hist, "a", newline="") as f:
        wr = csv.writer(f)
        if new:
            wr.writerow(["date", "clk_period_ns", "syn_imem", "total_instret", "total_cycles",
                         "target", "fmax_mhz", "area", "power_at_fmax_mw", "total_exec_time_us"])
        for t in targets:
            a = next(iter(t.get("area", {}).values()), {}).get("used")
            p = t.get("perf", {})
            wr.writerow([now, args.clk_period_ns, args.syn_imem,
                         sum(x["instret"] for x in sim), sum(x["cycles"] for x in sim),
                         t["name"], fmt(t.get("fmax_mhz"), ".3f", ""), a,
                         fmt(p.get("power_at_fmax_w") and p["power_at_fmax_w"] * 1000, ".3f", ""),
                         fmt(p.get("total_exec_time_us"), ".3f", "")])
    print(f"report: {args.logs}/benchmark_report.txt, benchmark_report.json, history.csv")
    if args.readme and update_readme(args.readme, readme_markdown(sim, targets, args, now)):
        print(f"report: updated the benchmark section of {args.readme}")


if __name__ == "__main__":
    main()
