# FPGA-Based High-Precision ADC Data Acquisition System

基于 FPGA 的高精度 ADC 数据采集系统，支持 OLED 实时显示和上位机波形分析。

## 功能特性

- **24位高精度 ADC 采集**: 基于 AD7193，支持 4.8kSPS 采样率
- **实时信号分析**: 频率测量、峰峰值计算
- **OLED 显示**: 实时显示电压、频率、光照强度
- **UART 数据传输**: 9600/115200 波特率可选
- **Python 上位机**: 实时波形显示、数据记录、CSV 导出

## 硬件平台

- **FPGA**: Xilinx Artix-7 (Nexys A7-100T)
- **ADC**: Digilent PmodAD5 (AD7193)
- **显示**: Digilent PmodOLED (SSD1306)
- **光照传感器**: Digilent PmodALS

## 项目结构

```
├── rtl/                    # Verilog 源代码
│   ├── top_with_24bit_adc.v    # 顶层模块
│   ├── ad7193_driver.v         # ADC 驱动
│   ├── signal_analyzer.v       # 信号分析模块
│   ├── oled/                   # OLED 显示模块
│   └── uart/                   # UART 通信模块
├── constraints/            # 约束文件
│   └── nexys_a7.xdc
├── software/               # 上位机软件
│   └── adc_monitor.py
├── docs/                   # 文档
└── sim/                    # 仿真文件
```

## 快速开始

### 硬件连接

| 模块 | PMOD 接口 | 引脚 |
|------|-----------|------|
| PmodAD5 (ADC) | JXADC | A13, A15, B16, B18 |
| PmodOLED | JA | C17, D18, G17, D17, E17, F18, G18 |
| PmodALS | JB | D14, H14, G16 |

### 综合与下载

1. 打开 Vivado 2020.2+
2. 创建新项目，添加 `rtl/` 下所有源文件
3. 添加约束文件 `constraints/nexys_a7.xdc`
4. 综合、实现、生成比特流
5. 下载到 FPGA

### 上位机使用

```bash
pip install pyqt5 pyqtgraph pyserial
python software/adc_monitor.py
```

## 系统架构

```
                    ┌─────────────┐
                    │   AD7193    │
                    │  24-bit ADC │
                    └──────┬──────┘
                           │ SPI
                    ┌──────▼──────┐
                    │    FPGA     │
                    │  ┌───────┐  │
    ┌───────┐       │  │Signal │  │       ┌───────┐
    │PmodALS├───SPI─┤  │Analyzer  │  ├─SPI─┤PmodOLED
    └───────┘       │  └───────┘  │       └───────┘
                    │             │
                    └──────┬──────┘
                           │ UART
                    ┌──────▼──────┐
                    │   上位机    │
                    │  波形显示   │
                    └─────────────┘
```

## 技术细节

### ADC 配置 (AD7193)

- 内部时钟模式
- 双极性输入 (-2.5V ~ +2.5V)
- 通道 1 (AIN1-AIN2)
- FS=1, 采样率约 4.8kSPS

### 信号分析

- 过零检测法测量频率
- 滑动窗口计算峰峰值
- 支持 0.1Hz ~ 1kHz 信号

## License

MIT License

## 作者

hachi11111

## 致谢

- Digilent 提供的 Pmod 模块参考设计
- Xilinx Vivado 开发工具
