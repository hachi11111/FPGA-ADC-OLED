# Hardware Setup Guide

## Required Components

| Component | Model | Quantity |
|-----------|-------|----------|
| FPGA Board | Digilent Nexys A7-100T | 1 |
| ADC Module | Digilent PmodAD5 (AD7193) | 1 |
| OLED Display | Digilent PmodOLED | 1 |
| Light Sensor | Digilent PmodALS | 1 |
| USB Cable | Micro-USB | 1 |

## Connection Diagram

```
Nexys A7-100T
┌─────────────────────────────────────────┐
│                                         │
│  JXADC ──────── PmodAD5 (ADC)          │
│                                         │
│  JA ─────────── PmodOLED               │
│                                         │
│  JB ─────────── PmodALS                │
│                                         │
│  USB-UART ───── PC (Serial Monitor)    │
│                                         │
└─────────────────────────────────────────┘
```

## Pin Mapping

### PmodAD5 (ADC) on JXADC
| Signal | FPGA Pin | Pmod Pin |
|--------|----------|----------|
| CS | A13 | Pin 1 |
| MOSI | A15 | Pin 2 |
| MISO | B16 | Pin 3 |
| SCLK | B18 | Pin 4 |

### PmodOLED on JA
| Signal | FPGA Pin | Pmod Pin |
|--------|----------|----------|
| CS | C17 | Pin 1 |
| MOSI | D18 | Pin 2 |
| SCLK | G17 | Pin 4 |
| DC | D17 | Pin 7 |
| RES | E17 | Pin 8 |
| VBAT | F18 | Pin 9 |
| VDD | G18 | Pin 10 |

### PmodALS on JB
| Signal | FPGA Pin | Pmod Pin |
|--------|----------|----------|
| CS | D14 | Pin 1 |
| SCLK | H14 | Pin 4 |
| MISO | G16 | Pin 3 |

## ADC Input Range

The AD7193 is configured for bipolar input:
- Input Range: -2.5V to +2.5V
- Resolution: 24-bit
- Sample Rate: ~4.8 kSPS

**Warning**: Do not exceed the input voltage range!
