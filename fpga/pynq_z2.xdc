# pynq_z2.xdc - pins of fpga/fpga_top.v on the TUL PYNQ-Z2 (Zynq-7020, xc7z020clg400-1)
# Pins checked against the official PYNQ-Z2 constraints (Xilinx PYNQ v2.7.0,
# boards/Pynq-Z2/base/vivado/constraints/base.xdc) and the board's 125 MHz PL clock (H16).
# All of these pins are in 3.3 V banks: IOSTANDARD LVCMOS33.

## 125 MHz clock into the PL (goes to the MMCM)
set_property -dict {PACKAGE_PIN H16 IOSTANDARD LVCMOS33} [get_ports sysclk]
create_clock -name sysclk -period 8.000 -waveform {0.000 4.000} [get_ports sysclk]

## BTN0: reset (1 = pressed)
set_property -dict {PACKAGE_PIN D19 IOSTANDARD LVCMOS33} [get_ports btn0]

## LD0..LD3: heartbeat, running, done, exit code bit 0
set_property -dict {PACKAGE_PIN R14 IOSTANDARD LVCMOS33} [get_ports {led[0]}]
set_property -dict {PACKAGE_PIN P14 IOSTANDARD LVCMOS33} [get_ports {led[1]}]
set_property -dict {PACKAGE_PIN N16 IOSTANDARD LVCMOS33} [get_ports {led[2]}]
set_property -dict {PACKAGE_PIN M14 IOSTANDARD LVCMOS33} [get_ports {led[3]}]

## UART on Pmod JA (top row: pin 1 = Y18, pin 2 = Y19, pin 5 = GND, pin 6 = 3.3 V)
##   JA pin 1 (uart_tx)  ->  CP2102 RXD
##   JA pin 2 (uart_rx)  <-  CP2102 TXD
##   JA pin 5 (GND)      ---  CP2102 GND        (do NOT connect the CP2102's 5V/3V3 pin)
set_property -dict {PACKAGE_PIN Y18 IOSTANDARD LVCMOS33} [get_ports uart_tx]
set_property -dict {PACKAGE_PIN Y19 IOSTANDARD LVCMOS33 PULLUP true} [get_ports uart_rx]

## The button and uart_rx are asynchronous to the 50 MHz clock (they go through 2
## flip-flops inside), and the LEDs and uart_tx are far slower than a clock period:
## no input/output timing to check on these pins.
set_false_path -from [get_ports {btn0 uart_rx}]
set_false_path -to   [get_ports {uart_tx led[*]}]
