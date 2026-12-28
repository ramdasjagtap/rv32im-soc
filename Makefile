# Makefile - the 5-stage pipelined RV32I CPU (code/*.v)
#
#   make                 same as make test
#   make test            run every program in .test/programs on the pipelined CPU
#                        and on the frozen single-cycle CPU (ref/single_cycle) and
#                        compare all registers and data memory (.test/compare.sh)
#   make run             the same comparison for rv32i_test.hex
#   make wave            run rv32i_test.hex on the pipelined CPU with a VCD dump
#                        (tb_compare.vcd) and open GTKWave
#   make test-decoder    unit test for the address decoder: RAM / UART / I/O (.test/tb_decoder.v)
#   make test-muldiv     unit test for the M unit, step 7a (.test/tb_muldiv.v)
#   make test-m          self-checking M-extension test in the pipeline (.test/m/mtest.S)
#   make test-csr        self-checking Zicsr + counters test in the pipeline, step 9a (.test/csr/csrtest.S)
#   make test-trap       self-checking trap test: ecall/ebreak/mret/illegal, step 9b (.test/trap/traptest.S)
#   make test-precise    self-checking precise-trap test: traps next to branches, stalls, divides, step 9c (.test/trap/precise.S)
#   make test-timer      unit test for the timer: mtime, mtimecmp, irq, step 9d-1 (.test/tb_timer.v)
#   make test-soc-timer  the timer inside the soc at 0x1000_2000, step 9d-2 (.test/timer/timer_soc.S)
#   make test-irq        the timer interrupt in the soc: masking, mcause/mepc, sweeps, stress, step 9d-3 (.test/timer/irq.S)
#   make test-irq-uart   the UART receive interrupt in the soc: MEIE/MEIP, echo, priority, step 9e (.test/uart/irq_uart.S)
#   make test-gpio       unit test for the GPIO: OUT, IN (synchroniser), DIR, OUT_SET/CLR/TGL, step 10a/10a+ (.test/tb_gpio.v)
#   make test-spi        unit test for the SPI master: 4 modes, clock divider, CS, against a device model, step 11a (.test/tb_spi.v)
#   make test-spi-irq    the done interrupt of code/spi.v, step 13a-2
#   make test-soc-spi    the SPI master inside the soc at 0x1000_4000, MOSI looped back to MISO, step 11b-1 (.test/spi/spi_soc.S)
#   make test-flash      sw/examples/flash.c on the board simulation: JEDEC ID of the W25Q64 model on Pmod JB, step 11b-2
#   make test-flash-rw   sw/examples/flash_rw.c on the board simulation: erase, program, read the W25Q64 model, step 11c
#   make test-i2c-master  code/i2c_master.v, the plain I2C master, against an MPU6050 model, step 12a (I2C_PART=1 START/STOP, 2 +WRITE, 3 +READ)
#   make test-i2c        code/i2c.v, i2c_master behind registers (step 12b)
#   make test-i2c-irq    the done interrupt of code/i2c.v, step 13a-1
#   make test-irq-bus    the SPI and I2C interrupts inside the soc, step 13a-3 (.test/irq/irq_bus.S)
#   make test-soc-i2c    the I2C master inside the soc at 0x1000_5000 with the MPU6050 model, step 12c-1 (.test/i2c/i2c_soc.S)
#   make test-irq-intc   the interrupt controller inside the soc at 0x1000_6000, step 13b-2 (.test/irq/irq_intc.S)
#   make test-intc       unit test for code/intc.v, the interrupt controller, step 13b-1
#   make test-adc        unit test for code/adc.v, the block that reads the XADC, step 16a-1
#   make test-soc-adc    the ADC block inside your soc, with its interrupt, step 16a-2
#   make test-fpga-adc   the XADC and the pins A0..A5 in fpga_top.v, step 16a-3
#   make test-knob       the step 16a-4 board program on fpga_top: a knob dims LD4, and the chip temperature (sw/examples/knob.c)
#   make test-dma-regs   unit test for code/dma.v: the registers, step 6a
#   make test-dma-tx     ... bytes from RAM to a device, step 6b
#   make test-dma-rx     ... and from a device to RAM, step 6c
#   make test-dmem-b     unit test for the second port of code/dmem.v, step 6d-1
#   make test-memread    does riscv.v say when a load is in the memory stage? step 6d-2
#   make test-soc-dma    DMA inside your soc: UART text, SPI bytes, one interrupt, step 6d-3
#   make test-dma-print  the step 6e board program: DMA prints while the CPU counts (sw/examples/dma_print.c)
#   make test-pwm        unit test for code/pwm.v, four PWM channels, step 14a-1
#   make test-soc-pwm    the PWM block inside the soc at 0x1000_7000, step 14a-2 (.test/pwm/pwm_soc.S)
#   make test-fade       sw/examples/fade.c on the board simulation: LD4 fades by PWM, step 14a-3
#   make test-tilt       sw/examples/tilt.c on the board simulation: the sensor's tilt dims LD4, step 14a-4
#   make test-riscv      the official riscv-tests (RV32I, M, machine mode) on code/soc.v; one: ARGS=rv32ui/lw
#   make check-bram      do imem.v and dmem.v become block RAM? asks the synthesis tool Yosys, step 15a (not in ci.sh)
#   make test-mpu        sw/examples/mpu.c on the board simulation: WHO_AM_I of the MPU6050 on Pmod JB, step 12c-2
#   make test-imu        sw/examples/imu.c on the board simulation: accel, temperature and gyro in real units, step 12c-3
#   make test-imu-irq    sw/examples/imu_irq.c: the same sensor read by interrupts, step 13a-4
#   make test-soc-gpio   the GPIO inside the soc at 0x1000_3000, decoder and read mux, step 10a-3 (.test/gpio/gpio_soc.S)
#   make test-buttons    sw/examples/buttons.c on the board simulation: button and key interrupts while main works, step 10b-3
#   make test-irq-gpio   the GPIO and the UART share irq_ext: one press one interrupt, polling the sources, step 10b-2 (.test/gpio/irq_gpio.S)
#   make test-rgb        the step 10a board program on fpga_top: switches, buttons, RGB LEDs (sw/examples/rgb.c)
#   make test-demo       the step 9e board demo on fpga_top: echo + blink + primes, no character lost (sw/examples/demo.c)
#   make test-divider    unit test for the iterative divider, step 7d (.test/tb_divider.v)
#   make test-uart-tx    unit test for the UART transmitter, step 8a (.test/tb_uart_tx.v)
#   make wave-uart-tx    the same with a VCD dump (tb_uart_tx.vcd), opened in GTKWave
#   make test-uart-rx    unit test for the UART receiver + loopback with uart_tx, step 8b
#   make wave-uart-rx    the same with a VCD dump (tb_uart_rx.vcd), opened in GTKWave
#   make test-uart       unit test for the UART registers (uart.v), step 8c
#   make wave-uart       the same with a VCD dump (tb_uart.vcd), opened in GTKWave
#   make test-soc-uart   the uart inside the soc: hi.S prints "Hi" and echoes (.test/tb_soc_uart.v)
#   make wave-soc-uart   the same with a VCD dump (tb_soc_uart.vcd), opened in GTKWave
#   make test-imem-write imem's write port: a program writes code to 0x100 and runs it (step 8e-1)
#   make test-boot       boot/boot.c receives a program over uart_rx and runs it (step 8e-2)
#   make test-fpga-top   fpga/fpga_top.v: MMCM, reset, LEDs, hi.S at 115200 baud (.test/tb_fpga_top.v)
#   make wave-fpga-top   the same with a VCD dump (tb_fpga_top.vcd), opened in GTKWave
#   make fpga PROG=fib   C program -> bitstream for the PYNQ-Z2 (build/fpga/fib/fpga_top.bit)
#   make fpga-sim PROG=fib  the same program on fpga_top in simulation, at 115200 baud
#   make fpga-program PROG=fib  load the bitstream into the board
#   make fpga-boot       bitstream with the bootloader (once); make fpga-program PROG=boot
#   make load PROG=fib   send a C program to the bootloader over the UART, then a terminal
#   make boot-sim PROG=fib  the same in simulation: bootloader + fib over uart_rx
#   make test-ref        the per-instruction unit tests (.test/tb.v) on the frozen
#                        single-cycle CPU; tb.v assumes 1 instruction per cycle
#   make run-ref         run rv32i_test.hex on the single-cycle CPU, dump registers
#   make c               build every C program in sw/examples (rv32i and rv32im), run it on both CPUs and the SoC
#   make SIM=modelsim    ModelSim instead of Icarus for test-ref / run-ref / gui
#   make clean
#
# Extra plusargs can be passed with ARGS, e.g.
#   make test-ref ARGS=+verbose    print passing cases too
#
# Benchmarking (everything lands in logs/, see the end of this file):
#   make bench           simulate the benchmarks, run every synthesis flow, report
#   make bench-sim       benchmarks only: cycles, instret, CPI/IPC, instr mix
#   make syn             Fmax / critical path / area / power for BENCH_TARGETS
#   make syn-vivado      Vivado, Artix-7          (VIVADO_PART)
#   make syn-quartus     Quartus, Cyclone IV E    (QUARTUS_DEVICE)
#   make syn-yosys       Yosys, sky130 HD cells   (SKY130_LIB)
#   make bench-report    combine sim + synthesis results into logs/benchmark_report.txt
#                        and regenerate the results section of bench/README.md
#   make bench-clean     remove build/ and the logs (keeps the report and history)
# Knobs: CLK_PERIOD_NS=10 BENCH_TARGETS="vivado quartus yosys" SYN_IMEM=ram|rom
#        BENCH_PROGS="sum fib fact sort bytes" TOGGLE_RATE=12.5% VIVADO_FLATTEN=rebuilt|none

SIM  ?= iverilog
ARGS ?=

CODE_DIR = code
TEST_DIR = .test
SRCS = $(addprefix $(CODE_DIR)/, \
       adder.v alu.v aludec.v branchunit.v controller.v datapath.v dmem.v dmem_lane.v extend.v \
       flopenr.v flopenrc.v flopr.v floprc.v hazard.v imem.v maindec.v mux2.v mux3.v \
       regfile.v riscv.v muldiv.v divider.v csr.v)
# the frozen single-cycle CPU: golden reference for every comparison
REF_DIR  = ref/single_cycle
REF_SRCS = $(addprefix $(REF_DIR)/, \
       adder.v alu.v aludec.v controller.v datapath.v dmem.v extend.v \
       flopr.v imem.v maindec.v mux2.v regfile.v riscv.v)
TB   = $(TEST_DIR)/tb.v
CMP_TB = $(TEST_DIR)/tb_compare.v
TOP  = tb
HEX  = rv32i_test.hex

# regfile.v uses i++, which needs SystemVerilog mode in both simulators
IVERILOG ?= iverilog
VVP      ?= vvp
VLIB     ?= vlib
VLOG     ?= vlog
VSIM     ?= vsim
GTKWAVE  ?= gtkwave

.PHONY: all test run wave test-ref run-ref gui compile clean c test-decoder test-muldiv test-m test-csr test-trap test-precise test-timer test-soc-timer test-irq test-irq-uart test-demo test-gpio test-soc-gpio test-rgb test-irq-gpio test-buttons test-spi test-spi-irq test-soc-spi test-flash test-flash-rw test-i2c-master test-i2c test-i2c-irq test-soc-i2c test-irq-bus test-intc test-irq-intc test-pwm test-soc-pwm test-fade test-tilt test-adc test-soc-adc test-fpga-adc test-knob test-dma-regs test-dma-tx test-dma-rx test-dmem-b test-memread test-soc-dma test-dma-print test-riscv check-bram test-mpu test-imu test-imu-irq test-divider test-uart-tx wave-uart-tx test-uart-rx wave-uart-rx test-uart wave-uart test-soc-uart wave-soc-uart test-fpga-top wave-fpga-top fpga fpga-sim fpga-program fpga-hex test-imem-write test-boot fpga-boot boot-sim load boot-hex boot-prog
.PHONY: bench bench-sim programs syn syn-vivado syn-quartus syn-yosys bench-report bench-clean

all: test

# ---- the pipelined CPU: compare against the single-cycle reference ----------
test:
	$(TEST_DIR)/compare.sh

run: $(HEX)
	$(TEST_DIR)/compare.sh $(HEX)

tb_compare.vcd: $(SRCS) $(CMP_TB) $(HEX)
	$(IVERILOG) -g2012 -Wno-timescale $(if $(shell grep -l InstrEn $(CODE_DIR)/riscv.v),-DSYNC_IMEM) -DVCD -o tb_compare.vvp $(CMP_TB) $(SRCS)
	$(VVP) -n tb_compare.vvp +hex=$(HEX) +cycles=400

wave: tb_compare.vcd
	$(GTKWAVE) tb_compare.vcd &

# ---- C programs (sw/): build and run them on both CPUs and on the SoC ---------
c:
	$(TEST_DIR)/run_c.sh

# ---- unit test: the address decoder -----------------------------------------
test-decoder:
	$(IVERILOG) -g2012 -Wall -Wno-timescale -o tb_decoder.vvp $(TEST_DIR)/tb_decoder.v $(CODE_DIR)/addr_decoder.v
	$(VVP) -n tb_decoder.vvp

# ---- unit test: the M unit (mul / div / rem) ----------------------------------
test-muldiv:
	$(IVERILOG) -g2012 -Wall -Wno-timescale -o tb_muldiv.vvp $(TEST_DIR)/tb_muldiv.v $(CODE_DIR)/muldiv.v
	$(VVP) -n tb_muldiv.vvp

# ---- the M extension inside the pipeline (self-checking program) ---------------
test-m:
	$(TEST_DIR)/run_m.sh

# ---- the official riscv-tests on the soc (.test/riscv-tests/README.md) -----------
test-riscv:
	$(TEST_DIR)/run_riscv_tests.sh $(ARGS)

# ---- Zicsr and the counters inside the pipeline (step 9a, self-checking program) --
test-csr:
	$(TEST_DIR)/run_csr.sh

# ---- traps: ecall, ebreak, mret, illegal instructions (step 9b, self-checking program) --
test-trap:
	$(TEST_DIR)/run_trap.sh

# ---- precise traps: difficult neighbours (step 9c, self-checking program) ----
test-precise:
	$(TEST_DIR)/run_precise.sh

# ---- unit test: the timer, mtime/mtimecmp (step 9d-1) --------------------------
test-timer:
	$(IVERILOG) -g2012 -Wall -Wno-timescale -o tb_timer.vvp $(TEST_DIR)/tb_timer.v $(CODE_DIR)/timer.v
	$(VVP) -n tb_timer.vvp $(ARGS)

# ---- the timer inside the soc (step 9d-2) ------------------------------------
test-soc-timer:
	$(TEST_DIR)/run_soc_timer.sh

# ---- the timer interrupt (step 9d-3, self-checking program in the soc) ----------
test-irq:
	$(TEST_DIR)/run_irq.sh

# ---- the UART receive interrupt (step 9e, self-checking program in the soc) -----
test-irq-uart:
	$(TEST_DIR)/run_irq_uart.sh

test-demo:
	$(TEST_DIR)/run_demo.sh

# ---- unit test: the GPIO (step 10a) --------------------------------------------
test-gpio:
	$(IVERILOG) -g2012 -Wall -Wno-timescale -o tb_gpio.vvp $(TEST_DIR)/tb_gpio.v $(CODE_DIR)/gpio.v
	$(VVP) -n tb_gpio.vvp $(ARGS)

I2C_PART ?= 3
test-i2c-master:
	$(IVERILOG) -g2012 -Wall -Wno-timescale -s tb_i2c_master -o tb_i2c_master.vvp $(TEST_DIR)/tb_i2c_master.v $(TEST_DIR)/sim_models/mpu6050.v $(CODE_DIR)/i2c_master.v
	$(VVP) -n tb_i2c_master.vvp +part=$(I2C_PART) $(ARGS)

test-i2c:
	$(IVERILOG) -g2012 -Wall -Wno-timescale -s tb_i2c -o tb_i2c.vvp $(TEST_DIR)/tb_i2c.v $(TEST_DIR)/sim_models/mpu6050.v $(CODE_DIR)/i2c.v $(CODE_DIR)/i2c_master.v
	$(VVP) -n tb_i2c.vvp $(ARGS)

test-spi:
	$(IVERILOG) -g2012 -Wall -Wno-timescale -o tb_spi.vvp $(TEST_DIR)/tb_spi.v $(CODE_DIR)/spi.v
	$(VVP) -n tb_spi.vvp $(ARGS)

test-mpu:
	$(TEST_DIR)/run_mpu.sh

test-imu-irq:
	$(TEST_DIR)/run_imu_irq.sh

test-imu:
	$(TEST_DIR)/run_imu.sh

test-i2c-irq:
	$(IVERILOG) -g2012 -Wall -Wno-timescale -s tb_i2c_irq -o tb_i2c_irq.vvp $(TEST_DIR)/tb_i2c_irq.v $(TEST_DIR)/sim_models/mpu6050.v $(CODE_DIR)/i2c.v $(CODE_DIR)/i2c_master.v
	$(VVP) -n tb_i2c_irq.vvp $(ARGS)

test-intc:
	$(IVERILOG) -g2012 -Wall -Wno-timescale -s tb_intc -o tb_intc.vvp $(TEST_DIR)/tb_intc.v $(CODE_DIR)/intc.v
	$(VVP) -n tb_intc.vvp $(ARGS)

test-irq-intc:
	$(TEST_DIR)/run_irq_intc.sh

test-soc-pwm:
	$(TEST_DIR)/run_soc_pwm.sh

test-fade:
	$(TEST_DIR)/run_fade.sh

test-tilt:
	$(TEST_DIR)/run_tilt.sh

check-bram:
	$(TEST_DIR)/check_bram.sh

test-adc:
	$(IVERILOG) -g2012 -Wall -Wno-timescale -s tb_adc -o tb_adc.vvp $(TEST_DIR)/tb_adc.v $(CODE_DIR)/adc.v
	$(VVP) -n tb_adc.vvp $(ARGS)

test-soc-adc:
	$(TEST_DIR)/run_soc_adc.sh

test-fpga-adc:
	$(TEST_DIR)/run_fpga_adc.sh

test-knob:
	$(TEST_DIR)/run_knob.sh

test-dma-regs:
	$(IVERILOG) -g2012 -Wall -Wno-timescale -s tb_dma -o tb_dma_regs.vvp $(TEST_DIR)/tb_dma.v $(CODE_DIR)/dma.v
	$(VVP) -n tb_dma_regs.vvp +regs $(ARGS)

test-dma-tx:
	$(IVERILOG) -g2012 -Wall -Wno-timescale -s tb_dma -o tb_dma_tx.vvp $(TEST_DIR)/tb_dma.v $(CODE_DIR)/dma.v
	$(VVP) -n tb_dma_tx.vvp $(ARGS)

test-dma-rx:
	$(IVERILOG) -g2012 -Wall -Wno-timescale -s tb_dma -o tb_dma_rx.vvp $(TEST_DIR)/tb_dma.v $(CODE_DIR)/dma.v
	$(VVP) -n tb_dma_rx.vvp +rx $(ARGS)

test-dmem-b:
	$(IVERILOG) -g2012 -Wall -Wno-timescale -s tb_dmem_b -o tb_dmem_b.vvp $(TEST_DIR)/tb_dmem_b.v $(CODE_DIR)/dmem.v $(CODE_DIR)/dmem_lane.v
	$(VVP) -n tb_dmem_b.vvp $(ARGS)

test-memread:
	$(IVERILOG) -g2012 -Wall -Wno-timescale -Wno-sensitivity-entire-array -s tb_memread -o tb_memread.vvp $(TEST_DIR)/tb_memread.v $(CODE_DIR)/*.v
	$(VVP) -n tb_memread.vvp $(ARGS)

test-soc-dma:
	$(TEST_DIR)/run_soc_dma.sh $(ARGS)

test-dma-print:
	$(TEST_DIR)/run_dma_print.sh

test-pwm:
	$(IVERILOG) -g2012 -Wall -Wno-timescale -s tb_pwm -o tb_pwm.vvp $(TEST_DIR)/tb_pwm.v $(CODE_DIR)/pwm.v
	$(VVP) -n tb_pwm.vvp $(ARGS)

test-irq-bus:
	$(TEST_DIR)/run_irq_bus.sh

test-soc-i2c:
	$(TEST_DIR)/run_soc_i2c.sh

test-spi-irq:
	$(IVERILOG) -g2012 -Wall -Wno-timescale -s tb_spi_irq -o tb_spi_irq.vvp $(TEST_DIR)/tb_spi_irq.v $(CODE_DIR)/spi.v
	$(VVP) -n tb_spi_irq.vvp $(ARGS)

test-soc-spi:
	$(TEST_DIR)/run_soc_spi.sh

test-flash:
	$(TEST_DIR)/run_flash.sh

test-flash-rw:
	$(TEST_DIR)/run_flash_rw.sh

test-soc-gpio:
	$(TEST_DIR)/run_soc_gpio.sh

test-rgb:
	$(TEST_DIR)/run_rgb.sh

test-irq-gpio:
	$(TEST_DIR)/run_irq_gpio.sh

test-buttons:
	$(TEST_DIR)/run_buttons.sh

# ---- unit test: the iterative divider (step 7d) --------------------------------
test-divider:
	$(IVERILOG) -g2012 -Wall -Wno-timescale -o tb_divider.vvp $(TEST_DIR)/tb_divider.v $(CODE_DIR)/divider.v
	$(VVP) -n tb_divider.vvp

# ---- unit test: the UART transmitter (step 8a) --------------------------------
test-uart-tx:
	$(IVERILOG) -g2012 -Wall -Wno-timescale -o tb_uart_tx.vvp $(TEST_DIR)/tb_uart_tx.v $(CODE_DIR)/uart_tx.v
	$(VVP) -n tb_uart_tx.vvp $(ARGS)

wave-uart-tx:
	$(IVERILOG) -g2012 -Wall -Wno-timescale -o tb_uart_tx.vvp $(TEST_DIR)/tb_uart_tx.v $(CODE_DIR)/uart_tx.v
	-$(VVP) -n tb_uart_tx.vvp +vcd $(ARGS)
	$(GTKWAVE) tb_uart_tx.vcd &

# ---- unit test: the UART receiver, and a loopback with the transmitter (step 8b) -
UART_RX_SRCS = $(TEST_DIR)/tb_uart_rx.v $(CODE_DIR)/uart_rx.v $(CODE_DIR)/uart_tx.v
test-uart-rx:
	$(IVERILOG) -g2012 -Wall -Wno-timescale -o tb_uart_rx.vvp $(UART_RX_SRCS)
	$(VVP) -n tb_uart_rx.vvp $(ARGS)

wave-uart-rx:
	$(IVERILOG) -g2012 -Wall -Wno-timescale -o tb_uart_rx.vvp $(UART_RX_SRCS)
	-$(VVP) -n tb_uart_rx.vvp +vcd $(ARGS)
	$(GTKWAVE) tb_uart_rx.vcd &

# ---- unit test: the UART registers the CPU sees (step 8c) ---------------------
UART_SRCS = $(TEST_DIR)/tb_uart.v $(CODE_DIR)/uart.v $(CODE_DIR)/uart_tx.v $(CODE_DIR)/uart_rx.v
test-uart:
	$(IVERILOG) -g2012 -Wall -Wno-timescale -o tb_uart.vvp $(UART_SRCS)
	$(VVP) -n tb_uart.vvp $(ARGS)

wave-uart:
	$(IVERILOG) -g2012 -Wall -Wno-timescale -o tb_uart.vvp $(UART_SRCS)
	-$(VVP) -n tb_uart.vvp +vcd $(ARGS)
	$(GTKWAVE) tb_uart.vcd &

# ---- the uart inside the soc: a program prints and echoes through it (step 8c) --
test-soc-uart:
	$(TEST_DIR)/run_soc_uart.sh $(ARGS)

wave-soc-uart:
	-$(TEST_DIR)/run_soc_uart.sh +vcd $(ARGS)
	$(GTKWAVE) tb_soc_uart.vcd &

# ---- imem gets a write port, for the bootloader (step 8e-1) --------------------
test-imem-write:
	$(TEST_DIR)/run_imem_write.sh $(ARGS)

# ---- the bootloader: load a program over the UART (step 8e-2) -------------------
test-boot:
	$(TEST_DIR)/run_boot.sh $(ARGS)

# ---- the PYNQ-Z2 top level: MMCM, reset, LEDs, 115200 baud (step 8d-2) --------
test-fpga-top:
	$(TEST_DIR)/run_fpga_top.sh $(ARGS)

wave-fpga-top:
	-$(TEST_DIR)/run_fpga_top.sh +vcd $(ARGS)
	$(GTKWAVE) tb_fpga_top.vcd &

# ---- the PYNQ-Z2 board: a C program baked into the bitstream (step 8d-3) -------
#   make fpga PROG=fib           build sw/examples/fib.c (rv32im), check it in simulation
#                                at 115200 baud, then synthesise, place, route, bitstream:
#                                build/fpga/fib/fpga_top.bit (+ timing.rpt, utilization.rpt)
#   make fpga-sim PROG=fib       only the board simulation (no Vivado)
#   make fpga-program PROG=fib   load build/fpga/fib/fpga_top.bit over the board's USB cable
PROG       ?= fib
FPGA_MARCH ?= rv32im
FPGA_PART  ?= xc7z020clg400-1
FPGA_XDC   ?= fpga/pynq_z2.xdc
FPGA_TOP_V ?= fpga/fpga_top.v
FPGA_OUT    = build/fpga/$(PROG)
FPGA_SW     = $(if $(filter rv32i,$(FPGA_MARCH)),build/sw,build/sw-$(FPGA_MARCH))/$(PROG)

fpga-hex:
	@MARCH=$(FPGA_MARCH) sw/build.sh sw/examples/$(PROG).c
	@mkdir -p $(FPGA_OUT)

fpga-sim: fpga-hex
	@$(IVERILOG) -g2012 -DTB_TOP=tb_board -s tb_board -o $(FPGA_OUT)/board.vvp \
	    -Ptb_board.TEXT_HEX=\"$(FPGA_SW)/text.hex\" -Ptb_board.DATA_HEX=\"$(FPGA_SW)/data_words.hex\" \
	    $(TEST_DIR)/tb_board.v $(TEST_DIR)/sim_models/xilinx_prims.v $(TEST_DIR)/sim_models/w25q64.v $(TEST_DIR)/sim_models/mpu6050.v $(FPGA_TOP_V) $(CODE_DIR)/*.v
	@echo "board simulation of $(PROG) (125 MHz in, 50 MHz CPU, terminal at 115200 baud):"
	@$(VVP) -n $(FPGA_OUT)/board.vvp $(ARGS) | grep -a -v -E '\$$finish|readmemh|^MMCM'

fpga: fpga-sim
	@test -f $(FPGA_XDC) || { echo "$(FPGA_XDC) does not exist yet (step 8d-3)"; exit 1; }
	@echo "Vivado: $(FPGA_PART), $(PROG) ... (log: $(FPGA_OUT)/vivado.log, takes a few minutes)"
	@PART=$(FPGA_PART) XDC=$(FPGA_XDC) OUT=$(FPGA_OUT) \
	    TEXT_HEX=$(abspath $(FPGA_SW)/text.hex) DATA_HEX=$(abspath $(FPGA_SW)/data_words.hex) \
	    $(VIVADO) -mode batch -nojournal -log $(FPGA_OUT)/vivado.log -source fpga/build.tcl > /dev/null \
	    || { grep -E "^(ERROR|CRITICAL WARNING)" $(FPGA_OUT)/vivado.log | head -20; exit 1; }
	@grep -E "^(CRITICAL WARNING)" $(FPGA_OUT)/vivado.log | head -10 || true
	@awk '/^FPGA_RESULT/ {split($$2, a, "="); printf "timing at 50 MHz: worst slack %s ns  %s\n", a[2], (a[2] >= 0 ? "(met)" : "(FAILED: the design is too slow)")}' $(FPGA_OUT)/vivado.log
	@echo "bitstream: $(FPGA_OUT)/fpga_top.bit"

# ---- the bootloader on the board (step 8e-3): ONE bitstream, programs over the UART --
#   make boot-sim PROG=fib       simulation: fpga_top with only the bootloader in imem,
#                                fib sent on uart_rx at 115200 baud, as load.py will do it
#   make fpga-boot               the bitstream with boot/boot.c in imem: build/fpga/boot/
#   make fpga-program PROG=boot  flash it (once)
#   make load PROG=fib           build fib for 0x200 and send it (no Vivado); opens a terminal
BOOT_OUT  = build/fpga/boot
BOOT_SW   = build/sw-$(FPGA_MARCH)-boot/$(PROG)

boot-hex:
	@mkdir -p $(BOOT_OUT)
	@$(RV_PREFIX)gcc -march=rv32i -mabi=ilp32 -Os -Wall -ffreestanding -fno-builtin -nostdlib -nostartfiles \
	    -ffunction-sections -Wl,--gc-sections -Wl,--no-warn-rwx-segments -T boot/boot.ld \
	    -o $(BOOT_OUT)/boot.elf boot/boot_start.S boot/boot.c
	@$(RV_PREFIX)objdump -d -M no-aliases $(BOOT_OUT)/boot.elf > $(BOOT_OUT)/boot.dis
	@$(PYTHON) $(BENCH_DIR)/scripts/mkhex.py --objdump $(RV_PREFIX)objdump $(BOOT_OUT)/boot.elf $(BOOT_OUT)/text.hex > /dev/null
	@echo 00000000 > $(BOOT_OUT)/data_words.hex
	@for k in 0 1 2 3; do echo 00 > $(BOOT_OUT)/data_words.hex.$$k; done
	@echo "bootloader: $$(( $$($(RV_PREFIX)size -A $(BOOT_OUT)/boot.elf | awk '$$1 == ".text" {print $$2}') / 4 )) of 128 words"

boot-prog:
	@BOOT=1 MARCH=$(FPGA_MARCH) sw/build.sh sw/examples/$(PROG).c

boot-sim: boot-hex boot-prog
	@$(PYTHON) -c "import sys; sys.path.insert(0, 'boot'); import packet; \
	    open('$(BOOT_SW)/packet.hex', 'w').writelines('%02x\\n' % b for b in packet.packet('$(BOOT_SW)/prog.elf'))"
	@$(IVERILOG) -g2012 -DTB_TOP=tb_board -s tb_board -o $(BOOT_OUT)/board.vvp \
	    -Ptb_board.TEXT_HEX=\"$(BOOT_OUT)/text.hex\" -Ptb_board.DATA_HEX=\"$(BOOT_OUT)/data_words.hex\" \
	    $(TEST_DIR)/tb_board.v $(TEST_DIR)/sim_models/xilinx_prims.v $(TEST_DIR)/sim_models/w25q64.v $(TEST_DIR)/sim_models/mpu6050.v $(FPGA_TOP_V) $(CODE_DIR)/*.v
	@echo "board simulation: bootloader in imem, $(PROG) sent over uart_rx (125 MHz in, 50 MHz CPU, 115200 baud):"
	@$(VVP) -n $(BOOT_OUT)/board.vvp +packet=$(BOOT_SW)/packet.hex $(ARGS) | grep -a -v -E '\$$finish|readmemh|^MMCM'

fpga-boot: boot-sim
	@test -f $(FPGA_XDC) || { echo "$(FPGA_XDC) does not exist"; exit 1; }
	@echo "Vivado: $(FPGA_PART), bootloader ... (log: $(BOOT_OUT)/vivado.log, about 2 minutes)"
	@PART=$(FPGA_PART) XDC=$(FPGA_XDC) OUT=$(BOOT_OUT) \
	    TEXT_HEX=$(abspath $(BOOT_OUT)/text.hex) DATA_HEX=$(abspath $(BOOT_OUT)/data_words.hex) \
	    $(VIVADO) -mode batch -nojournal -log $(BOOT_OUT)/vivado.log -source fpga/build.tcl > /dev/null \
	    || { grep -E "^(ERROR|CRITICAL WARNING)" $(BOOT_OUT)/vivado.log | head -20; exit 1; }
	@awk '/^FPGA_RESULT/ {split($$2, a, "="); printf "timing at 50 MHz: worst slack %s ns  %s\n", a[2], (a[2] >= 0 ? "(met)" : "(FAILED: the design is too slow)")}' $(BOOT_OUT)/vivado.log
	@echo "bitstream: $(BOOT_OUT)/fpga_top.bit   next: make fpga-program PROG=boot, then make load PROG=..."

load: boot-prog
	@$(PYTHON) sw/load.py $(BOOT_SW)/prog.elf $(if $(PORT),--port $(PORT)) $(ARGS)

fpga-program:
	@test -f $(FPGA_OUT)/fpga_top.bit || { echo "no $(FPGA_OUT)/fpga_top.bit: run make fpga PROG=$(PROG) first"; exit 1; }
	@BIT=$(abspath $(FPGA_OUT)/fpga_top.bit) $(VIVADO) -mode batch -nojournal -log $(FPGA_OUT)/program.log \
	    -source fpga/program.tcl > /dev/null || { grep -E "^ERROR" $(FPGA_OUT)/program.log | head -5; \
	    echo "is the PYNQ-Z2 on, its USB (PROG/UART) cable in, and boot jumper JP1 on JTAG?"; exit 1; }
	@echo "programmed: $(PROG). Terminal: python3 -m serial.tools.miniterm /dev/serial/by-id/<your adapter> 115200"
	@echo "(the adapter is NOT one of the two Xilinx_TUL entries; press BTN0 to run the program again)"

# ---- the single-cycle reference with the per-instruction tests (.test/tb.v) --
ifeq ($(SIM),iverilog)

compile: tb.vvp

tb.vvp: $(REF_SRCS) $(TB)
	$(IVERILOG) -g2012 -Wall -Wno-timescale -s $(TOP) -o $@ $(REF_SRCS) $(TB)

test-ref: tb.vvp $(HEX)
	$(VVP) -n tb.vvp $(ARGS)

run-ref: tb.vvp $(HEX)
	$(VVP) -n tb.vvp +run_hex $(ARGS)

gui: wave

else ifeq ($(SIM),modelsim)

compile: work/_info

work/_info: $(REF_SRCS) $(TB)
	@test -d work || $(VLIB) work
	$(VLOG) -sv -work work $(REF_SRCS) $(TB)

test-ref: work/_info $(HEX)
	$(VSIM) -c -onfinish exit -do "run -all" work.$(TOP) $(ARGS)

run-ref: work/_info $(HEX)
	$(VSIM) -c -onfinish exit -do "run -all" work.$(TOP) +run_hex $(ARGS)

gui: work/_info $(HEX)
	$(VSIM) -voptargs=+acc -onfinish stop -do "add wave -r /$(TOP)/*; run -all" work.$(TOP) $(ARGS) &

else
$(error SIM must be iverilog or modelsim, got '$(SIM)')
endif

clean:
	rm -rf tb.vvp tb.vcd tb_decoder.vvp tb_muldiv.vvp tb_divider.vvp tb_timer.vvp tb_uart_tx.vvp tb_uart_tx.vcd tb_uart_rx.vvp tb_uart_rx.vcd tb_uart.vvp tb_uart.vcd tb_soc_uart.vcd tb_fpga_top.vcd tb_compare.vvp tb_compare.vcd rv32i_results.log work transcript vsim.wlf

# =============================================================================
# Benchmarking
# =============================================================================
# Simulation  (Icarus): every program in BENCH_PROGS runs twice:
#   - on the single-cycle reference in .test/tb.v's +bench mode -> instructions
#     retired, branch and instruction mix, result check (the instruction stream
#     is a property of the program, identical on both CPUs);
#   - on the pipelined CPU in .test/tb_compare.v -> clock cycles, plus a check
#     that all 31 registers and data memory equal the reference.
#   bench/scripts/pipe_stats.py merges both into logs/sim/<prog>.{log,stats}:
#   cycles = pipelined cycles, so CPI = pipelined cycles / instructions.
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
	@grep -H -E '^(check|cycles|instret)=' $(SIM_STATS)

$(BUILD)/cmp_ref.vvp: $(CMP_TB) $(REF_SRCS)
	@mkdir -p $(dir $@)
	$(IVERILOG) -g2012 -Wno-timescale -DREF -o $@ $(CMP_TB) $(REF_SRCS)

$(BUILD)/cmp_dut.vvp: $(CMP_TB) $(SRCS)
	@mkdir -p $(dir $@)
	$(IVERILOG) -g2012 -Wno-timescale -o $@ $(CMP_TB) $(SRCS)

$(LOGS)/sim/%.stats: $(BUILD)/programs/%.hex $(BENCH_DIR)/programs/%.S tb.vvp \
                     $(BUILD)/cmp_ref.vvp $(BUILD)/cmp_dut.vvp $(BENCH_DIR)/scripts/pipe_stats.py
	@mkdir -p $(dir $@)
	$(VVP) -n tb.vvp +bench +hex=$< +name=$* +stats=$(LOGS)/sim/$*.ref.stats +log=$(LOGS)/sim/$*.ref.log \
	    +cycles=$(BENCH_CYCLES) +clk_ns=$(CLK_PERIOD_NS) \
	    $$(sed -n 's/^# EXPECT x\([0-9]*\) 0x\([0-9a-fA-F]*\).*/+expect_reg=\1 +expect=\2/p' $(BENCH_DIR)/programs/$*.S) \
	    > /dev/null
	$(PYTHON) $(BENCH_DIR)/scripts/pipe_stats.py --hex $< --ref-stats $(LOGS)/sim/$*.ref.stats \
	    --cmp-ref $(BUILD)/cmp_ref.vvp --cmp-dut $(BUILD)/cmp_dut.vvp \
	    --vvp $(VVP) --max-cycles $(BENCH_CYCLES) --out $@ --log $(LOGS)/sim/$*.log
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
	    --cpu-name "5-stage pipelined RV32IM" --stages 5 \
	    --compare $(LOGS)/single_cycle/benchmark_report.json --compare-name single-cycle \
	    --readme bench/README.md

# logs/benchmark_report.txt, logs/history.csv and logs/single_cycle/ (the frozen
# single-cycle results used for the comparison table) are tracked in git, keep them
bench-clean:
	rm -rf $(BUILD) $(LOGS)/sim $(LOGS)/vivado $(LOGS)/quartus $(LOGS)/yosys \
	       $(LOGS)/benchmark_report.json
