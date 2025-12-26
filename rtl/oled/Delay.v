//============================================================================
// Module:  Delay
// Description: Millisecond delay generator for OLED timing
// Author:  hachi11111
// Date:    2024-12
//============================================================================

`timescale 1ns / 1ps

module Delay(
    input  wire        CLK,
    input  wire        RST,
    input  wire [11:0] DELAY_MS,
    input  wire        DELAY_EN,
    output wire        DELAY_FIN
);

    // 100MHz clock: 100,000 cycles = 1ms
    localparam CLK_PER_MS = 100000;
    
    reg [16:0] ms_cnt    = 17'd0;
    reg [11:0] delay_cnt = 12'd0;
    reg        temp_fin  = 1'b0;
    
    assign DELAY_FIN = temp_fin;

    always @(posedge CLK) begin
        if (RST == 1'b1) begin
            ms_cnt    <= 17'd0;
            delay_cnt <= 12'd0;
            temp_fin  <= 1'b0;
        end
        else begin
            if (DELAY_EN == 1'b1) begin
                if (delay_cnt < DELAY_MS) begin
                    temp_fin <= 1'b0;
                    if (ms_cnt < CLK_PER_MS - 1)
                        ms_cnt <= ms_cnt + 1'b1;
                    else begin
                        ms_cnt    <= 17'd0;
                        delay_cnt <= delay_cnt + 1'b1;
                    end
                end
                else begin
                    temp_fin <= 1'b1;
                end
            end
            else begin
                ms_cnt    <= 17'd0;
                delay_cnt <= 12'd0;
                temp_fin  <= 1'b0;
            end
        end
    end

endmodule
