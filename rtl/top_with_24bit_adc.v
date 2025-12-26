//============================================================================
// Project: FPGA-Based High-Precision ADC Data Acquisition System
// Module:  top_with_24bit_adc
// Description: Top-level module integrating ADC, OLED, ALS, and UART
// Author:  hachi11111
// Date:    2024-12
//============================================================================

`timescale 1ns / 1ps

module top_with_24bit_adc (
    input  wire        CLK,         // 100MHz system clock
    input  wire        RST,         // Active-high reset button

    // --- ADC Interface (AD7193) ---
    output wire        ADC_CS,
    output wire        ADC_SCLK,
    input  wire        ADC_MISO,
    output wire        ADC_MOSI,

    // --- ALS Interface (PmodALS) ---
    output wire        ALS_CS,
    output wire        ALS_SCLK,
    input  wire        ALS_MISO,

    // --- OLED Interface (SPI/Control) ---
    output wire        OLED_SCLK,
    output wire        OLED_MOSI,
    output wire        OLED_DC,
    output wire        OLED_CS,
    output wire        OLED_RES,
    output wire        OLED_VBAT,
    output wire        OLED_VDD,

    // --- UART Interface ---
    output wire        UART_TX,
    input  wire        uart_rx_1,
    output wire        uart_tx_1
);

    //========================================================================
    // 1) Power-on Reset Delay
    //========================================================================
    reg  [27:0] pwr_delay;
    reg         sys_rst_n;

    always @(posedge CLK or posedge RST) begin
        if (RST) begin
            pwr_delay <= 28'd0;
            sys_rst_n <= 1'b0;
        end else if (pwr_delay < 28'd10_000_000) begin
            pwr_delay <= pwr_delay + 1'b1;
            sys_rst_n <= 1'b0;
        end else begin
            sys_rst_n <= 1'b1;
        end
    end

    //========================================================================
    // 2) ADC Driver Instance (AD7193)
    //========================================================================
    wire [23:0] adc_raw;
    wire        adc_valid;

    ad7193_driver adc_inst (
        .clk          (CLK),
        .rst_n        (sys_rst_n),
        .read_trigger (1'b1),
        .spi_cs       (ADC_CS),
        .spi_sclk     (ADC_SCLK),
        .spi_miso     (ADC_MISO),
        .spi_mosi     (ADC_MOSI),
        .adc_data     (adc_raw),
        .data_valid   (adc_valid)
    );

    //========================================================================
    // 3) Signal Analyzer: Frequency & Vpp
    //========================================================================
    wire [31:0] freq_x10;
    wire [23:0] vpp_data;

    signal_analyzer analyzer_inst (
        .clk        (CLK),
        .rst_n      (sys_rst_n),
        .adc_data   (adc_raw),
        .data_valid (adc_valid),
        .freq_x10   (freq_x10),
        .vpp_data   (vpp_data)
    );

    //========================================================================
    // 4) Ambient Light Sensor (PmodALS)
    //========================================================================
    wire [7:0]  light_data;
    wire        light_valid;
    reg  [19:0] als_timer;
    reg         als_trig;

    always @(posedge CLK) begin
        if (!sys_rst_n) begin
            als_timer <= 20'd0;
            als_trig  <= 1'b0;
        end else if (als_timer >= 20'd1_000_000) begin
            als_timer <= 20'd0;
            als_trig  <= 1'b1;
        end else begin
            als_timer <= als_timer + 1'b1;
            als_trig  <= 1'b0;
        end
    end

    pmodals_reader als_inst (
        .clk          (CLK),
        .rst_n        (sys_rst_n),
        .read_trigger (als_trig),
        .light_data   (light_data),
        .data_valid   (light_valid),
        .spi_cs       (ALS_CS),
        .spi_sclk     (ALS_SCLK),
        .spi_miso     (ALS_MISO)
    );

    //========================================================================
    // 5) UART Controller & Transmitter
    //========================================================================
    wire [7:0] uart_tx_data;
    wire       uart_tx_valid;
    wire       uart_tx_ready;

    adc24_uart_controller uart_ctrl (
        .clk           (CLK),
        .rst_n         (sys_rst_n),
        .adc_data      (adc_raw),
        .data_valid    (adc_valid),
        .uart_tx_data  (uart_tx_data),
        .uart_tx_valid (uart_tx_valid),
        .uart_tx_ready (uart_tx_ready)
    );

    uart_tx #(
        .CLK_FRE   (100),
        .BAUD_RATE (9600)
    ) uart_inst (
        .clk           (CLK),
        .rst_n         (sys_rst_n),
        .tx_data       (uart_tx_data),
        .tx_data_valid (uart_tx_valid),
        .tx_data_ready (uart_tx_ready),
        .tx_pin        (UART_TX)
    );

    //========================================================================
    // 6) OLED Display Controller
    //========================================================================
    wire oled_init_fin;
    wire oled_run_fin;

    wire init_cs, init_sdo, init_sclk, init_dc;
    wire run_cs,  run_sdo,  run_sclk,  run_dc;

    reg  [110:0] oled_state;
    wire         init_en;
    wire         run_en;

    // OLED refresh timer (50ms)
    reg  [22:0] oled_timer;
    reg         oled_tick;

    always @(posedge CLK) begin
        if (!sys_rst_n) begin
            oled_timer <= 23'd0;
            oled_tick  <= 1'b0;
        end else if (oled_timer >= 23'd5_000_000) begin
            oled_timer <= 23'd0;
            oled_tick  <= 1'b1;
        end else begin
            oled_timer <= oled_timer + 1'b1;
            oled_tick  <= 1'b0;
        end
    end

    // OLED State Machine
    localparam [110:0]
        S_IDLE  = "Idle",
        S_INIT  = "OledInitialize",
        S_RUN   = "OledRun";

    always @(posedge CLK) begin
        if (!sys_rst_n) begin
            oled_state <= S_IDLE;
        end else begin
            case (oled_state)
                S_IDLE: oled_state <= S_INIT;
                S_INIT: if (oled_init_fin) oled_state <= S_RUN;
                S_RUN:  ; // Keep running
                default: oled_state <= S_IDLE;
            endcase
        end
    end

    assign init_en = (oled_state == S_INIT);
    assign run_en  = (oled_state == S_RUN);

    // OLED Init Module
    OledInit oled_init_inst (
        .CLK  (CLK),
        .RST  (~sys_rst_n),
        .EN   (init_en),
        .FIN  (oled_init_fin),
        .CS   (init_cs),
        .DC   (init_dc),
        .SCLK (init_sclk),
        .SDO  (init_sdo),
        .RES  (OLED_RES),
        .VBAT (OLED_VBAT),
        .VDD  (OLED_VDD)
    );

    // OLED Display Module
    OledAdc oled_disp_inst (
        .CLK        (CLK),
        .RST        (~sys_rst_n),
        .EN         (run_en),
        .FREQ_X10   (freq_x10),
        .VPP_DATA   (vpp_data),
        .LIGHT_DATA (light_data),
        .DATA_VALID (oled_tick),
        .CS         (run_cs),
        .SDO        (run_sdo),
        .SCLK       (run_sclk),
        .DC         (run_dc),
        .FIN        (oled_run_fin)
    );

    // SPI Mux
    assign OLED_CS   = (oled_state == S_INIT) ? init_cs   : run_cs;
    assign OLED_MOSI = (oled_state == S_INIT) ? init_sdo  : run_sdo;
    assign OLED_SCLK = (oled_state == S_INIT) ? init_sclk : run_sclk;
    assign OLED_DC   = (oled_state == S_INIT) ? init_dc   : run_dc;

    //========================================================================
    // 7) Secondary UART (Command Interface)
    //========================================================================
    uart_sin_cmd #(
        .CLK_FRE   (100),
        .BAUD_RATE (115200)
    ) u_uart_cmd (
        .clk     (CLK),
        .rst_n   (sys_rst_n),
        .uart_rx (uart_rx_1),
        .uart_tx (uart_tx_1)
    );

endmodule
