//============================================================================
// Module:  signal_analyzer
// Description: Real-time signal analysis - frequency and Vpp measurement
// Author:  hachi11111
// Date:    2024-12
//============================================================================

`timescale 1ns / 1ps

module signal_analyzer (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [23:0] adc_data,
    input  wire        data_valid,
    
    output reg  [31:0] freq_x10,   // Frequency * 10 (0.1Hz resolution)
    output reg  [23:0] vpp_data    // Peak-to-peak value
);

    parameter CLK_FREQ = 100_000_000;

    // Hysteresis threshold for zero-crossing detection
    localparam [23:0] HYSTERESIS = 24'd300_000;
    
    // Minimum valid period (filters out noise, max ~1200Hz)
    localparam [31:0] MIN_PERIOD_LIMIT = 32'd83_333;

    // Timeout limit (1.5 seconds)
    localparam [31:0] TIMEOUT_LIMIT = 32'd150_000_000;

    // Averaging parameters
    localparam [3:0] AVG_SHIFT = 3'd3;
    localparam [3:0] AVG_COUNT = 4'd8;

    // Frequency calculation numerator (calibrated)
    localparam [63:0] FREQ_CALC_NUMERATOR = 64'd7_017_543_860;

    // Vpp calibration thresholds
    localparam [23:0] CODE_PER_VOLT = 24'd3_355_443;
    localparam [23:0] LIMIT_0_6V    = 24'd2_013_266;
    localparam [23:0] LIMIT_2_0V    = 24'd6_710_886;

    //=========================================================================
    // 1. Dynamic DC Offset Removal
    //=========================================================================
    reg  [47:0] dc_accumulator;
    wire [23:0] dynamic_center;
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            dc_accumulator <= {24'hD70A3D, 24'd0};
        end
        else if (data_valid) begin
            if (adc_data > dynamic_center)
                dc_accumulator <= dc_accumulator + (adc_data - dynamic_center);
            else
                dc_accumulator <= dc_accumulator - (dynamic_center - adc_data);
        end
    end
    
    assign dynamic_center = dc_accumulator[47:24];

    //=========================================================================
    // 2. Schmitt Trigger for Zero-Crossing Detection
    //=========================================================================
    reg sq_wave;
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            sq_wave <= 1'b0;
        else if (data_valid) begin
            if (adc_data > (dynamic_center + HYSTERESIS))
                sq_wave <= 1'b1;
            else if (adc_data < (dynamic_center - HYSTERESIS))
                sq_wave <= 1'b0;
        end
    end

    //=========================================================================
    // 3. Frequency Measurement with Averaging
    //=========================================================================
    reg        sq_wave_d;
    wire       sq_wave_posedge;
    reg [31:0] period_cnt;
    reg [63:0] period_sum;
    reg [3:0]  avg_idx;
    reg [31:0] timeout_cnt;

    assign sq_wave_posedge = (~sq_wave_d & sq_wave);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sq_wave_d   <= 1'b0;
            period_cnt  <= 32'd0;
            freq_x10    <= 32'd0;
            timeout_cnt <= 32'd0;
            period_sum  <= 64'd0;
            avg_idx     <= 4'd0;
        end
        else begin
            sq_wave_d  <= sq_wave;
            period_cnt <= period_cnt + 1'b1;
            
            // Timeout detection
            if (timeout_cnt < TIMEOUT_LIMIT)
                timeout_cnt <= timeout_cnt + 1'b1;
            else begin
                freq_x10   <= 32'd0;
                period_sum <= 64'd0;
                avg_idx    <= 4'd0;
            end

            if (sq_wave_posedge) begin
                // Filter out glitches
                if (period_cnt > MIN_PERIOD_LIMIT) begin
                    timeout_cnt <= 32'd0;
                    period_sum  <= period_sum + period_cnt;
                    avg_idx     <= avg_idx + 1'b1;

                    if (avg_idx == (AVG_COUNT - 1)) begin
                        freq_x10   <= FREQ_CALC_NUMERATOR / period_sum;
                        period_sum <= 64'd0;
                        avg_idx    <= 4'd0;
                    end
                end
                
                if (period_cnt > MIN_PERIOD_LIMIT)
                    period_cnt <= 32'd0;
            end
        end
    end

    //=========================================================================
    // 4. Peak-to-Peak Measurement with Calibration
    //=========================================================================
    reg [23:0] curr_max;
    reg [23:0] curr_min;
    reg [31:0] vpp_update_cnt;
    reg [23:0] raw_vpp;
    reg [63:0] calc_temp;
    
    localparam VPP_REFRESH_TICKS = CLK_FREQ / 5;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            curr_max       <= 24'd0;
            curr_min       <= 24'hFFFFFF;
            vpp_data       <= 24'd0;
            vpp_update_cnt <= 32'd0;
            raw_vpp        <= 24'd0;
        end
        else begin
            // Track min/max
            if (data_valid) begin
                if (adc_data > curr_max) curr_max <= adc_data;
                if (adc_data < curr_min) curr_min <= adc_data;
            end

            // Periodic Vpp update
            if (vpp_update_cnt < VPP_REFRESH_TICKS) begin
                vpp_update_cnt <= vpp_update_cnt + 1'b1;
            end
            else begin
                vpp_update_cnt <= 32'd0;
                
                // Calculate raw Vpp
                if (curr_max >= curr_min)
                    raw_vpp = curr_max - curr_min;
                else
                    raw_vpp = 24'd0;

                // Apply calibration
                if (raw_vpp < LIMIT_0_6V) begin
                    calc_temp = raw_vpp * 100;
                    vpp_data  <= calc_temp / 102;
                end
                else if (raw_vpp < LIMIT_2_0V) begin
                    calc_temp = raw_vpp * 100;
                    vpp_data  <= calc_temp / 107;
                end
                else begin
                    vpp_data <= raw_vpp;
                end

                // Reset for next measurement window
                curr_max <= 24'd0;
                curr_min <= 24'hFFFFFF;
            end
        end
    end

endmodule
