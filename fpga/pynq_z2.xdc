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

## GPIO (step 10a): fpga_top ports btn[3:1], sw[1:0], led4[2:0], led5[2:0] ([0] red, [1] green, [2] blue)
## Pins from TUL's general PYNQ-Z2 constraints (pynq-z2_v1.0.xdc), two copies compared.
##   GPIO bit 0..2  BTN1..BTN3      bit 3..4  SW0, SW1
##   GPIO bit 8..10 LD4 R, G, B     bit 11..13 LD5 R, G, B
set_property -dict {PACKAGE_PIN D20 IOSTANDARD LVCMOS33} [get_ports {btn[1]}]
set_property -dict {PACKAGE_PIN L20 IOSTANDARD LVCMOS33} [get_ports {btn[2]}]
set_property -dict {PACKAGE_PIN L19 IOSTANDARD LVCMOS33} [get_ports {btn[3]}]
set_property -dict {PACKAGE_PIN M20 IOSTANDARD LVCMOS33} [get_ports {sw[0]}]
set_property -dict {PACKAGE_PIN M19 IOSTANDARD LVCMOS33} [get_ports {sw[1]}]
set_property -dict {PACKAGE_PIN N15 IOSTANDARD LVCMOS33} [get_ports {led4[0]}]
set_property -dict {PACKAGE_PIN G17 IOSTANDARD LVCMOS33} [get_ports {led4[1]}]
set_property -dict {PACKAGE_PIN L15 IOSTANDARD LVCMOS33} [get_ports {led4[2]}]
set_property -dict {PACKAGE_PIN M15 IOSTANDARD LVCMOS33} [get_ports {led5[0]}]
set_property -dict {PACKAGE_PIN L14 IOSTANDARD LVCMOS33} [get_ports {led5[1]}]
set_property -dict {PACKAGE_PIN G14 IOSTANDARD LVCMOS33} [get_ports {led5[2]}]

## SPI (step 11b) on Pmod JB, top row (pin 1 = W14 ... pin 4 = T10, pin 5 = GND, pin 6 = 3.3 V),
## the Digilent Pmod SPI order. Same TUL constraints file as the GPIO pins (jb[0..3]).
##   JB pin 1  spi_cs_n  ->  W25Q64 /CS          JB pin 2  spi_mosi  ->  W25Q64 DI
##   JB pin 3  spi_miso  <-  W25Q64 DO           JB pin 4  spi_sclk  ->  W25Q64 CLK
##   JB pin 5  GND       ---  GND                 JB pin 6  3.3 V     ---  VCC, /WP, /HOLD
## spi_miso has a pull-up: the flash lets DO float while /CS = 1.
set_property -dict {PACKAGE_PIN W14 IOSTANDARD LVCMOS33} [get_ports spi_cs_n]
set_property -dict {PACKAGE_PIN Y14 IOSTANDARD LVCMOS33} [get_ports spi_mosi]
set_property -dict {PACKAGE_PIN T11 IOSTANDARD LVCMOS33 PULLUP true} [get_ports spi_miso]
set_property -dict {PACKAGE_PIN T10 IOSTANDARD LVCMOS33} [get_ports spi_sclk]

## I2C (step 12c) on Pmod JB, bottom row (pin 9 = V12, pin 10 = W13, pin 11 = GND, pin 12 = 3.3 V)
##   JB pin 9   i2c_scl  <->  GY-521 SCL          JB pin 10  i2c_sda  <->  GY-521 SDA
##   JB pin 11  GND      ---  GND                 JB pin 12  3.3 V    ---  VCC
## Open drain: fpga_top only pulls low or lets go. The GY-521 has the real pull-up resistors;
## the FPGA's weak ones keep the lines high when nothing is plugged in.
set_property -dict {PACKAGE_PIN V12 IOSTANDARD LVCMOS33 PULLUP true} [get_ports i2c_scl]
set_property -dict {PACKAGE_PIN W13 IOSTANDARD LVCMOS33 PULLUP true} [get_ports i2c_sda]

## PWM (step 14a): channels 0, 1, 2 share LD4 red, green, blue with the GPIO (in fpga_top.v).
## Channel 3 has its own pin, for a servo's signal wire: JB pin 8 (W16). Pin 7 (V16) is free.
## A servo needs its own 5 V supply; join its GND with JB pin 11. Never power it from the Pmod.
set_property -dict {PACKAGE_PIN W16 IOSTANDARD LVCMOS33} [get_ports pwm_pin]

## Analog inputs (step 16a-3): the Arduino header pins A0..A5, to the XADC through the board's
## resistor dividers (3.3 V at the pin = 1 V at the XADC). NEVER more than 3.3 V on them.
##   ain_p[0] A0 = VAUX1    ain_p[1] A1 = VAUX9    ain_p[2] A2 = VAUX6
##   ain_p[3] A3 = VAUX15   ain_p[4] A4 = VAUX5    ain_p[5] A5 = VAUX13
set_property -dict {PACKAGE_PIN E17 IOSTANDARD LVCMOS33} [get_ports {ain_p[0]}]
set_property -dict {PACKAGE_PIN D18 IOSTANDARD LVCMOS33} [get_ports {ain_n[0]}]
set_property -dict {PACKAGE_PIN E18 IOSTANDARD LVCMOS33} [get_ports {ain_p[1]}]
set_property -dict {PACKAGE_PIN E19 IOSTANDARD LVCMOS33} [get_ports {ain_n[1]}]
set_property -dict {PACKAGE_PIN K14 IOSTANDARD LVCMOS33} [get_ports {ain_p[2]}]
set_property -dict {PACKAGE_PIN J14 IOSTANDARD LVCMOS33} [get_ports {ain_n[2]}]
set_property -dict {PACKAGE_PIN K16 IOSTANDARD LVCMOS33} [get_ports {ain_p[3]}]
set_property -dict {PACKAGE_PIN J16 IOSTANDARD LVCMOS33} [get_ports {ain_n[3]}]
set_property -dict {PACKAGE_PIN J20 IOSTANDARD LVCMOS33} [get_ports {ain_p[4]}]
set_property -dict {PACKAGE_PIN H20 IOSTANDARD LVCMOS33} [get_ports {ain_n[4]}]
set_property -dict {PACKAGE_PIN G19 IOSTANDARD LVCMOS33} [get_ports {ain_p[5]}]
set_property -dict {PACKAGE_PIN G20 IOSTANDARD LVCMOS33} [get_ports {ain_n[5]}]

## The button and uart_rx are asynchronous to the 50 MHz clock (they go through 2
## flip-flops inside), and the LEDs and uart_tx are far slower than a clock period:
## no input/output timing to check on these pins.
## SPI: SCLK, MOSI and CS all come from registers of the same 50 MHz clock, at most 25 MHz,
## and MISO is sampled half an SCLK period after the flash changed it: the timing
## between FPGA and flash is set by spi.v's counters, not by the clock-to-pin delay.
set_false_path -from [get_ports {btn0 uart_rx btn[*] sw[*] spi_miso i2c_sda}]
set_false_path -to   [get_ports {uart_tx led[*] led4[*] led5[*] spi_sclk spi_mosi spi_cs_n i2c_scl i2c_sda pwm_pin}]
