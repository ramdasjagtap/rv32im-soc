# Makefile - simulate the single-cycle RV32I CPU (code/*.v) with .test/tb.v
#
#   make                 run the RV32I instruction tests (Icarus Verilog)
#   make test            same as above
#   make run             run the program in rv32i_test.hex and dump registers
#   make wave            run the tests with a VCD dump and open GTKWave
#   make SIM=modelsim    use ModelSim instead of Icarus (works with every target)
#   make gui SIM=modelsim  open the ModelSim GUI with all tb signals in the wave
#   make clean
#
# Extra plusargs can be passed with ARGS, e.g.
#   make test ARGS=+verbose        print passing cases too
#   make test ARGS=+log=my.log     log file name (default rv32i_results.log)
#   make run  ARGS=+cycles=5000    raise the cycle limit for rv32i_test.hex
#
# Benchmarking (everything lands in logs/, see the end of this file):
#   make bench           simulate the benchmarks, run every synthesis flow, report
#   make bench-sim       benchmarks only: cycles, instret, CPI/IPC, instr mix
#   make syn             Fmax / critical path / area / power for BENCH_TARGETS
#   make syn-vivado      Vivado, Artix-7          (VIVADO_PART)
#   make syn-quartus     Quartus, Cyclone IV E    (QUARTUS_DEVICE)
#   make syn-yosys       Yosys, sky130 HD cells   (SKY130_LIB)
#   make bench-report    combine sim + synthesis results into logs/benchmark_report.txt
#                        and regenerate the results section of README.md
#   make bench-clean     remove build/ and the logs (keeps the report and history)
# Knobs: CLK_PERIOD_NS=10 BENCH_TARGETS="vivado quartus yosys" SYN_IMEM=ram|rom
#        BENCH_PROGS="sum fib fact sort bytes" TOGGLE_RATE=12.5% VIVADO_FLATTEN=rebuilt|none

SIM  ?= iverilog
ARGS ?=

CODE_DIR = code
TEST_DIR = .test
SRCS = $(addprefix $(CODE_DIR)/, \
       adder.v alu.v aludec.v controller.v datapath.v dmem.v extend.v \
       flopr.v imem.v maindec.v mux2.v regfile.v riscv.v)
TB   = $(TEST_DIR)/tb.v
TOP  = tb
HEX  = rv32i_test.hex

# regfile.v uses i++, which needs SystemVerilog mode in both simulators
IVERILOG ?= iverilog
VVP      ?= vvp
VLIB     ?= vlib
VLOG     ?= vlog
VSIM     ?= vsim
GTKWAVE  ?= gtkwave

.PHONY: all test run wave gui compile clean
.PHONY: bench bench-sim programs syn syn-vivado syn-quartus syn-yosys bench-report bench-clean

all: test

ifeq ($(SIM),iverilog)

compile: tb.vvp

tb.vvp: $(SRCS) $(TB)
	$(IVERILOG) -g2012 -Wall -Wno-timescale -s $(TOP) -o $@ $(SRCS) $(TB)

test: tb.vvp $(HEX)
	$(VVP) -n tb.vvp $(ARGS)

run: tb.vvp $(HEX)
	$(VVP) -n tb.vvp +run_hex $(ARGS)

tb.vcd: tb.vvp $(HEX)
	$(VVP) -n tb.vvp +vcd $(ARGS)

wave: tb.vcd
	$(GTKWAVE) tb.vcd &

gui: wave

else ifeq ($(SIM),modelsim)

compile: work/_info

work/_info: $(SRCS) $(TB)
	@test -d work || $(VLIB) work
	$(VLOG) -sv -work work $(SRCS) $(TB)

test: work/_info $(HEX)
	$(VSIM) -c -onfinish exit -do "run -all" work.$(TOP) $(ARGS)

run: work/_info $(HEX)
	$(VSIM) -c -onfinish exit -do "run -all" work.$(TOP) +run_hex $(ARGS)

gui: work/_info $(HEX)
	$(VSIM) -voptargs=+acc -onfinish stop -do "add wave -r /$(TOP)/*; run -all" work.$(TOP) $(ARGS) &

wave: gui

else
$(error SIM must be iverilog or modelsim, got '$(SIM)')
endif

clean:
	rm -rf tb.vvp tb.vcd rv32i_results.log work transcript vsim.wlf

# =============================================================================
# Benchmarking
# =============================================================================
# Simulation  (Icarus): every program in BENCH_PROGS runs on the CPU in .test/tb.v's
#   +bench mode -> cycles, instructions retired, CPI/IPC, branch and
#   instruction mix, result check.  logs/sim/<prog>.{log,stats}
# Synthesis: bench/rtl/soc_top.v (core + imem + dmem) through each tool in
#   BENCH_TARGETS -> Fmax, critical path, area, power.  logs/<tool>/
# Report: bench/scripts/report.py joins both (execution time = cycles x Tmin,
#   MIPS, latency, throughput, energy per instruction) into
#   logs/benchmark_report.{txt,json} and appends a line to logs/history.csv.
#
# The synthesis runs are only redone when a source, a script or one of the
# knobs below changes; use make -B syn-<tool> to force a rerun.

BENCH_PROGS    ?= sum fib fact sort bytes
BENCH_TARGETS  ?= vivado quartus yosys
CLK_PERIOD_NS  ?= 10
SYN_IMEM       ?= ram
TOGGLE_RATE    ?= 12.5%
BENCH_CYCLES   ?= 1000000

VIVADO_PART    ?= xc7a35tcpg236-1
VIVADO_FLATTEN ?= rebuilt
QUARTUS_FAMILY ?= Cyclone IV E
QUARTUS_DEVICE ?= EP4CE115F29C7
SKY130_LIB     ?= $(firstword $(wildcard $(HOME)/.ciel/ciel/sky130/versions/*/sky130A/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib))
# sky130 dfxtp_1 (tt, 25C, 1.8V): clock-to-Q and setup, added to ABC's
# combinational delay to get the minimum clock period
ASIC_TCQ_NS    ?= 0.30
ASIC_TSU_NS    ?= 0.15

VIVADO         ?= vivado
QUARTUS_SH     ?= $(or $(shell command -v quartus_sh),$(HOME)/intelFPGA_lite/20.1/quartus/bin/quartus_sh)
YOSYS          ?= yosys
PYTHON         ?= python3
RV_PREFIX      ?= riscv64-unknown-elf-

BENCH_DIR  = bench
BUILD      = build
LOGS       = logs

ifeq ($(SYN_IMEM),rom)
SYN_DEFINES = IMEM_ROM
SYN_RTL     = $(SRCS)
else ifeq ($(SYN_IMEM),ram)
SYN_DEFINES =
SYN_RTL     = $(filter-out $(CODE_DIR)/imem.v,$(SRCS)) $(BENCH_DIR)/rtl/imem_load.v
else
$(error SYN_IMEM must be ram or rom, got '$(SYN_IMEM)')
endif
SYN_RTL += $(BENCH_DIR)/rtl/soc_top.v

# Environment shared by all synthesis scripts
SYN_ENV = SYN_SRCS="$(abspath $(SYN_RTL))" SYN_DEFINES="$(SYN_DEFINES)" \
          CLK_PERIOD_NS="$(CLK_PERIOD_NS)" TOGGLE_RATE="$(TOGGLE_RATE)"

# Rewritten only when a knob changes, so the synthesis runs depend on it
SYN_CONFIG = $(BUILD)/syn_config.txt
$(SYN_CONFIG): FORCE
	@mkdir -p $(BUILD)
	@echo "$(CLK_PERIOD_NS) $(SYN_IMEM) $(TOGGLE_RATE) $(VIVADO_PART) $(VIVADO_FLATTEN) $(QUARTUS_FAMILY) $(QUARTUS_DEVICE) $(SKY130_LIB)" > $@.tmp
	@cmp -s $@.tmp $@ && rm -f $@.tmp || mv $@.tmp $@
FORCE:

bench: bench-sim syn
	$(MAKE) --no-print-directory bench-report

# ---- Benchmark programs: assemble, link at 0, convert to $readmemh -----------
PROG_HEX = $(BENCH_PROGS:%=$(BUILD)/programs/%.hex)

programs: $(PROG_HEX)

$(BUILD)/programs/%.hex: $(BENCH_DIR)/programs/%.S $(BENCH_DIR)/scripts/mkhex.py
	@mkdir -p $(dir $@)
	$(RV_PREFIX)as -march=rv32i -mabi=ilp32 -o $(@:.hex=.o) $<
	$(RV_PREFIX)ld -m elf32lriscv -Ttext=0 -o $(@:.hex=.elf) $(@:.hex=.o)
	$(RV_PREFIX)objdump -d $(@:.hex=.elf) > $(@:.hex=.dis)
	$(PYTHON) $(BENCH_DIR)/scripts/mkhex.py --objdump $(RV_PREFIX)objdump $(@:.hex=.elf) $@

# ---- Simulation benchmarks --------------------------------------------------
# The "# EXPECT xN 0xVALUE" line of each program becomes the result check.
SIM_STATS = $(BENCH_PROGS:%=$(LOGS)/sim/%.stats)

bench-sim: $(SIM_STATS)
	@echo "Simulation benchmarks: $(LOGS)/sim/"
	@grep -H '^check=' $(SIM_STATS)

$(LOGS)/sim/%.stats: $(BUILD)/programs/%.hex $(BENCH_DIR)/programs/%.S tb.vvp
	@mkdir -p $(dir $@)
	$(VVP) -n tb.vvp +bench +hex=$< +name=$* +stats=$@ +log=$(LOGS)/sim/$*.log \
	    +cycles=$(BENCH_CYCLES) +clk_ns=$(CLK_PERIOD_NS) \
	    $$(sed -n 's/^# EXPECT x\([0-9]*\) 0x\([0-9a-fA-F]*\).*/+expect_reg=\1 +expect=\2/p' $(BENCH_DIR)/programs/$*.S) \
	    > /dev/null
	@grep -q '^halted=1' $@ || { echo "$*: did not halt, see $(LOGS)/sim/$*.log"; exit 1; }
	@grep -q '^check=FAIL' $@ && { echo "$*: WRONG RESULT, see $(LOGS)/sim/$*.log"; exit 1; } || true

# ---- Synthesis flows ---------------------------------------------------------
SYN_DEPS = $(SYN_RTL) $(SYN_CONFIG) $(if $(filter rom,$(SYN_IMEM)),$(HEX))

syn: $(BENCH_TARGETS:%=syn-%)

syn-vivado:  $(LOGS)/vivado/vivado_summary.txt
syn-quartus: $(LOGS)/quartus/quartus_summary.txt
syn-yosys:   $(LOGS)/yosys/yosys_area.rpt

$(LOGS)/vivado/vivado_summary.txt: $(SYN_DEPS) $(BENCH_DIR)/scripts/vivado.tcl
	@rm -rf $(BUILD)/vivado && mkdir -p $(BUILD)/vivado $(dir $@)
	@$(if $(filter rom,$(SYN_IMEM)),cp $(HEX) $(BUILD)/vivado/)
	@echo "Vivado: $(VIVADO_PART), $(CLK_PERIOD_NS) ns ... (log: $(LOGS)/vivado/vivado.log)"
	@cd $(BUILD)/vivado && $(SYN_ENV) VIVADO_PART="$(VIVADO_PART)" VIVADO_FLATTEN="$(VIVADO_FLATTEN)" RPT_DIR="$(abspath $(dir $@))" \
	    $(VIVADO) -mode batch -nojournal -log $(abspath $(dir $@))/vivado.log \
	    -source $(abspath $(BENCH_DIR)/scripts/vivado.tcl) > /dev/null \
	    || { tail -25 $(abspath $(dir $@))/vivado.log; exit 1; }
	@cat $@

$(LOGS)/quartus/quartus_summary.txt: $(SYN_DEPS) $(BENCH_DIR)/scripts/quartus.tcl $(BENCH_DIR)/scripts/quartus_sta.tcl
	@rm -rf $(BUILD)/quartus && mkdir -p $(BUILD)/quartus $(dir $@)
	@$(if $(filter rom,$(SYN_IMEM)),cp $(HEX) $(BUILD)/quartus/)
	@echo "Quartus: $(QUARTUS_DEVICE), $(CLK_PERIOD_NS) ns ... (log: $(LOGS)/quartus/quartus.log)"
	@cd $(BUILD)/quartus && $(SYN_ENV) QUARTUS_FAMILY="$(QUARTUS_FAMILY)" QUARTUS_DEVICE="$(QUARTUS_DEVICE)" \
	    RPT_DIR="$(abspath $(dir $@))" STA_SCRIPT="$(abspath $(BENCH_DIR)/scripts/quartus_sta.tcl)" \
	    $(QUARTUS_SH) -t $(abspath $(BENCH_DIR)/scripts/quartus.tcl) > $(abspath $(dir $@))/quartus.log 2>&1 \
	    || { grep -E '^(Error|Critical Warning)' $(abspath $(dir $@))/quartus.log | head -25; exit 1; }
	@cat $@

$(LOGS)/yosys/yosys_area.rpt: $(SYN_DEPS) $(BENCH_DIR)/scripts/yosys_sky130.tcl
	@test -n "$(SKY130_LIB)" || { echo "SKY130_LIB not found, pass SKY130_LIB=/path/to/sky130_fd_sc_hd__tt_025C_1v80.lib"; exit 1; }
	@rm -rf $(BUILD)/yosys && mkdir -p $(BUILD)/yosys $(dir $@)
	@$(if $(filter rom,$(SYN_IMEM)),cp $(HEX) $(BUILD)/yosys/)
	@echo "Yosys: sky130 HD, $(CLK_PERIOD_NS) ns ... (log: $(LOGS)/yosys/yosys.log)"
	@cd $(BUILD)/yosys && $(SYN_ENV) SKY130_LIB="$(SKY130_LIB)" RPT_DIR="$(abspath $(dir $@))" \
	    $(YOSYS) -q -l $(abspath $(dir $@))/yosys.log -c $(abspath $(BENCH_DIR)/scripts/yosys_sky130.tcl) > /dev/null \
	    || { tail -25 $(abspath $(dir $@))/yosys.log; exit 1; }
	@grep -E 'Chip area|Number of cells' $@ | tail -2

# ---- Report -------------------------------------------------------------------
bench-report:
	$(PYTHON) $(BENCH_DIR)/scripts/report.py --logs $(LOGS) --progs $(BENCH_PROGS) \
	    --targets $(BENCH_TARGETS) --clk-period-ns $(CLK_PERIOD_NS) --syn-imem $(SYN_IMEM) \
	    --asic-lib "$(SKY130_LIB)" --asic-tcq-ns $(ASIC_TCQ_NS) --asic-tsu-ns $(ASIC_TSU_NS) \
	    --readme README.md

# logs/benchmark_report.txt and logs/history.csv are tracked in git, keep them
bench-clean:
	rm -rf $(BUILD) $(LOGS)/sim $(LOGS)/vivado $(LOGS)/quartus $(LOGS)/yosys \
	       $(LOGS)/benchmark_report.json
