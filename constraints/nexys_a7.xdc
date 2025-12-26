##============================================================================
## Constraints file for Nexys A7-100T
## Project: FPGA-Based High-Precision ADC Data Acquisition System
## Author:  hachi11111
## Date:    2024-12
##============================================================================

## Clock (100MHz)
set_property PACKAGE_PIN E3 [get_ports CLK]
set_property IOSTANDARD LVCMOS33 [get_ports CLK]
create_clock -period 10.000 -name sys_clk [get_ports CLK]

## Reset Button (Active High)
set_property PACKAGE_PIN J15 [get_ports RST]
set_property IOSTANDARD LVCMOS33 [get_ports RST]

##============================================================================
## UART Interface
##============================================================================
set_property PACKAGE_PIN D4 [get_ports UART_TX]
set_property IOSTANDARD LVCMOS33 [get_ports UART_TX]

set_property PACKAGE_PIN F6 [get_ports uart_tx_1]
set_property IOSTANDARD LVCMOS33 [get_ports uart_tx_1]

set_property PACKAGE_PIN J2 [get_ports uart_rx_1]
set_property IOSTANDARD LVCMOS33 [get_ports uart_rx_1]

##============================================================================
## PmodAD5 (AD7193 ADC) on JXADC Connector
##============================================================================
## JXADC Pin 1 -> A13 (CS)
## JXADC Pin 2 -> A15 (MOSI/DIN)
## JXADC Pin 3 -> B16 (MISO/DOUT)
## JXADC Pin 4 -> B18 (SCLK)
set_property PACKAGE_PIN A13 [get_ports ADC_CS]
set_property PACKAGE_PIN A15 [get_ports ADC_MOSI]
set_property PACKAGE_PIN B16 [get_ports ADC_MISO]
set_property PACKAGE_PIN B18 [get_ports ADC_SCLK]

set_property IOSTANDARD LVCMOS33 [get_ports ADC_CS]
set_property IOSTANDARD LVCMOS33 [get_ports ADC_MOSI]
set_property IOSTANDARD LVCMOS33 [get_ports ADC_MISO]
set_property IOSTANDARD LVCMOS33 [get_ports ADC_SCLK]

##============================================================================
## PmodOLED on JA Connector
##============================================================================
## JA Pin 1  -> C17 (CS)
## JA Pin 2  -> D18 (MOSI)
## JA Pin 4  -> G17 (SCLK)
## JA Pin 7  -> D17 (DC)
## JA Pin 8  -> E17 (RES)
## JA Pin 9  -> F18 (VBAT)
## JA Pin 10 -> G18 (VDD)
set_property PACKAGE_PIN C17 [get_ports OLED_CS]
set_property PACKAGE_PIN D18 [get_ports OLED_MOSI]
set_property PACKAGE_PIN G17 [get_ports OLED_SCLK]
set_property PACKAGE_PIN D17 [get_ports OLED_DC]
set_property PACKAGE_PIN E17 [get_ports OLED_RES]
set_property PACKAGE_PIN F18 [get_ports OLED_VBAT]
set_property PACKAGE_PIN G18 [get_ports OLED_VDD]

set_property IOSTANDARD LVCMOS33 [get_ports OLED_CS]
set_property IOSTANDARD LVCMOS33 [get_ports OLED_MOSI]
set_property IOSTANDARD LVCMOS33 [get_ports OLED_SCLK]
set_property IOSTANDARD LVCMOS33 [get_ports OLED_DC]
set_property IOSTANDARD LVCMOS33 [get_ports OLED_RES]
set_property IOSTANDARD LVCMOS33 [get_ports OLED_VBAT]
set_property IOSTANDARD LVCMOS33 [get_ports OLED_VDD]

##============================================================================
## PmodALS (Ambient Light Sensor) on JB Connector
##============================================================================
set_property PACKAGE_PIN D14 [get_ports ALS_CS]
set_property PACKAGE_PIN H14 [get_ports ALS_SCLK]
set_property PACKAGE_PIN G16 [get_ports ALS_MISO]

set_property IOSTANDARD LVCMOS33 [get_ports ALS_CS]
set_property IOSTANDARD LVCMOS33 [get_ports ALS_SCLK]
set_property IOSTANDARD LVCMOS33 [get_ports ALS_MISO]

##============================================================================
## Configuration
##============================================================================
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property CFGBVS VCCO [current_design]
