//============================================================================
// Module:  SpiCtrl
// Description: SPI controller for OLED display
// Author:  hachi11111
// Date:    2024-12
//============================================================================

`timescale 1ns / 1ps

module SpiCtrl(
    input  wire       CLK,
    input  wire       RST,
    input  wire       SPI_EN,
    input  wire [7:0] SPI_DATA,
    output wire       CS,
    output wire       SDO,
    output wire       SCLK,
    output wire       SPI_FIN
);

    localparam IDLE = 2'd0;
    localparam SEND = 2'd1;
    localparam DONE = 2'd2;

    reg [1:0] state     = IDLE;
    reg [7:0] shift_reg = 8'h00;
    reg [3:0] bit_cnt   = 4'd0;
    reg [4:0] clk_div   = 5'd0;
    
    reg temp_sdo  = 1'b1;
    reg temp_sclk = 1'b1;
    reg temp_cs   = 1'b1;
    reg temp_fin  = 1'b0;

    assign CS      = temp_cs;
    assign SDO     = temp_sdo;
    assign SCLK    = temp_sclk;
    assign SPI_FIN = temp_fin;

    always @(posedge CLK) begin
        if (RST == 1'b1) begin
            state     <= IDLE;
            temp_cs   <= 1'b1;
            temp_sclk <= 1'b1;
            temp_sdo  <= 1'b1;
            temp_fin  <= 1'b0;
            bit_cnt   <= 4'd0;
            clk_div   <= 5'd0;
        end
        else begin
            case (state)
                IDLE: begin
                    temp_cs   <= 1'b1;
                    temp_sclk <= 1'b1;
                    temp_fin  <= 1'b0;
                    if (SPI_EN == 1'b1) begin
                        shift_reg <= SPI_DATA;
                        temp_cs   <= 1'b0;
                        bit_cnt   <= 4'd8;
                        clk_div   <= 5'd0;
                        state     <= SEND;
                    end
                end
                
                SEND: begin
                    if (clk_div < 5'd16) begin
                        clk_div <= clk_div + 1'b1;
                    end
                    else begin
                        clk_div <= 5'd0;
                        if (temp_sclk == 1'b1) begin
                            temp_sclk <= 1'b0;
                            temp_sdo  <= shift_reg[7];
                        end
                        else begin
                            temp_sclk <= 1'b1;
                            shift_reg <= {shift_reg[6:0], 1'b0};
                            if (bit_cnt == 4'd1)
                                state <= DONE;
                            else
                                bit_cnt <= bit_cnt - 1'b1;
                        end
                    end
                end
                
                DONE: begin
                    temp_cs  <= 1'b1;
                    temp_fin <= 1'b1;
                    if (SPI_EN == 1'b0) begin
                        temp_fin <= 1'b0;
                        state    <= IDLE;
                    end
                end
                
                default: state <= IDLE;
            endcase
        end
    end

endmodule
