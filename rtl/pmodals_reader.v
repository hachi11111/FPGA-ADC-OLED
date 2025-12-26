//============================================================================
// Module:  pmodals_reader
// Description: SPI driver for PmodALS ambient light sensor
// Author:  hachi11111
// Date:    2024-12
//============================================================================

`timescale 1ns / 1ps

module pmodals_reader(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       read_trigger,
    output reg  [7:0] light_data,
    output reg        data_valid,
    output reg        spi_cs,
    output reg        spi_sclk,
    input  wire       spi_miso,
    output wire [15:0] debug_shift_reg
);

    // State definitions
    localparam S_IDLE     = 3'd0;
    localparam S_CS_LOW   = 3'd1;
    localparam S_TRANSFER = 3'd2;
    localparam S_CS_HIGH  = 3'd3;
    localparam S_DONE     = 3'd4;
    
    reg [2:0]  state;
    reg [4:0]  bit_counter;
    reg [15:0] shift_reg;
    
    // SPI clock divider (100MHz / 50 = 2MHz)
    reg [5:0] clk_divider;
    reg       spi_clk_tick;
    
    // Delay counter
    reg [7:0] delay_counter;

    assign debug_shift_reg = shift_reg;

    // Clock divider
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            clk_divider  <= 6'd0;
            spi_clk_tick <= 1'b0;
        end
        else begin
            if (state == S_TRANSFER) begin
                if (clk_divider >= 6'd24) begin
                    clk_divider  <= 6'd0;
                    spi_clk_tick <= 1'b1;
                end
                else begin
                    clk_divider  <= clk_divider + 1'b1;
                    spi_clk_tick <= 1'b0;
                end
            end
            else begin
                clk_divider  <= 6'd0;
                spi_clk_tick <= 1'b0;
            end
        end
    end
    
    // Main state machine
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state         <= S_IDLE;
            spi_cs        <= 1'b1;
            spi_sclk      <= 1'b0;
            bit_counter   <= 5'd0;
            shift_reg     <= 16'd0;
            light_data    <= 8'd0;
            data_valid    <= 1'b0;
            delay_counter <= 8'd0;
        end
        else begin
            data_valid <= 1'b0;
            
            case (state)
                S_IDLE: begin
                    spi_cs        <= 1'b1;
                    spi_sclk      <= 1'b0;
                    bit_counter   <= 5'd0;
                    delay_counter <= 8'd0;
                    if (read_trigger)
                        state <= S_CS_LOW;
                end
                
                S_CS_LOW: begin
                    spi_cs   <= 1'b0;
                    spi_sclk <= 1'b0;
                    if (delay_counter >= 8'd10) begin
                        delay_counter <= 8'd0;
                        shift_reg     <= 16'd0;
                        bit_counter   <= 5'd0;
                        state         <= S_TRANSFER;
                    end
                    else begin
                        delay_counter <= delay_counter + 1'b1;
                    end
                end
                
                S_TRANSFER: begin
                    if (spi_clk_tick) begin
                        spi_sclk <= ~spi_sclk;
                        
                        // Sample on falling edge
                        if (spi_sclk == 1'b1) begin
                            shift_reg   <= {shift_reg[14:0], spi_miso};
                            bit_counter <= bit_counter + 1'b1;
                            
                            if (bit_counter >= 5'd15)
                                state <= S_CS_HIGH;
                        end
                    end
                end
                
                S_CS_HIGH: begin
                    spi_cs   <= 1'b1;
                    spi_sclk <= 1'b0;
                    if (delay_counter >= 8'd10) begin
                        delay_counter <= 8'd0;
                        state         <= S_DONE;
                    end
                    else begin
                        delay_counter <= delay_counter + 1'b1;
                    end
                end
                
                S_DONE: begin
                    // Extract 8-bit data from shift register
                    // PmodALS format: 000 DDDDDDDD 0000
                    light_data <= shift_reg[11:4];
                    data_valid <= 1'b1;
                    state      <= S_IDLE;
                end
                
                default: state <= S_IDLE;
            endcase
        end
    end
    
endmodule
