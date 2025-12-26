//============================================================================
// Module:  adc24_uart_controller
// Description: UART controller for 24-bit ADC data transmission
// Author:  hachi11111
// Date:    2024-12
//============================================================================

`timescale 1ns / 1ps

module adc24_uart_controller(
    input  wire        clk,
    input  wire        rst_n,
    input  wire [23:0] adc_data,
    input  wire        data_valid,
    output reg  [7:0]  uart_tx_data,
    output reg         uart_tx_valid,
    input  wire        uart_tx_ready
);

    parameter CLK_FREQ = 100_000_000;
    
    // Wait 300ms between transmissions
    localparam [31:0] WAIT_COUNT_MAX = (CLK_FREQ / 1000) * 300;

    // State definitions
    localparam S_IDLE      = 5'd0;
    localparam S_CALC_INT  = 5'd2;
    localparam S_CALC_D1   = 5'd3;
    localparam S_CALC_D2   = 5'd4;
    localparam S_CALC_D3   = 5'd5;
    localparam S_CALC_D4   = 5'd6;
    localparam S_CALC_D5   = 5'd7;
    localparam S_CALC_D6   = 5'd8;
    localparam S_SEND_SIGN = 5'd9;
    localparam S_WAIT_SIGN = 5'd10;
    localparam S_SEND_INT  = 5'd11;
    localparam S_WAIT_INT  = 5'd12;
    localparam S_SEND_DOT  = 5'd13;
    localparam S_WAIT_DOT  = 5'd14;
    localparam S_SEND_D1   = 5'd15;
    localparam S_WAIT_D1   = 5'd16;
    localparam S_SEND_D2   = 5'd17;
    localparam S_WAIT_D2   = 5'd18;
    localparam S_SEND_D3   = 5'd19;
    localparam S_WAIT_D3   = 5'd20;
    localparam S_SEND_D4   = 5'd21;
    localparam S_WAIT_D4   = 5'd22;
    localparam S_SEND_D5   = 5'd23;
    localparam S_WAIT_D5   = 5'd24;
    localparam S_SEND_D6   = 5'd25;
    localparam S_WAIT_D6   = 5'd26;
    localparam S_SEND_CR   = 5'd27;
    localparam S_WAIT_CR   = 5'd28;
    localparam S_SEND_LF   = 5'd29;
    localparam S_WAIT_LF   = 5'd30;
    
    reg [4:0]  state;
    reg [23:0] raw_abs;
    reg [7:0]  char_sign;
    reg [27:0] calc_temp;
    reg [23:0] remainder;
    
    reg [7:0] ascii_int;
    reg [7:0] ascii_d1, ascii_d2, ascii_d3, ascii_d4, ascii_d5, ascii_d6;
    reg [31:0] timer_cnt;

    localparam [23:0] ZERO_POINT = 24'h800000;

    function [7:0] to_ascii;
        input [3:0] val;
        begin
            to_ascii = {4'h3, val};
        end
    endfunction

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state         <= S_IDLE;
            uart_tx_valid <= 1'b0;
            uart_tx_data  <= 8'd0;
            raw_abs       <= 24'd0;
            char_sign     <= "+";
            calc_temp     <= 28'd0;
            remainder     <= 24'd0;
            timer_cnt     <= 32'd0;
        end
        else begin
            if (timer_cnt < WAIT_COUNT_MAX)
                timer_cnt <= timer_cnt + 1'b1;

            case (state)
                S_IDLE: begin
                    uart_tx_valid <= 1'b0;
                    
                    if ((timer_cnt >= WAIT_COUNT_MAX) && data_valid) begin
                        if (adc_data >= ZERO_POINT) begin
                            char_sign <= "+";
                            raw_abs   <= adc_data - ZERO_POINT;
                        end
                        else begin
                            char_sign <= "-";
                            raw_abs   <= ZERO_POINT - adc_data;
                        end
                        timer_cnt <= 32'd0;
                        state     <= S_CALC_INT;
                    end
                end
                
                S_CALC_INT: begin
                    calc_temp <= raw_abs * 3'd5;
                    ascii_int <= to_ascii(calc_temp[26:24]);
                    remainder <= calc_temp[23:0];
                    state     <= S_CALC_D1;
                end
                
                S_CALC_D1: begin calc_temp = remainder * 4'd10; ascii_d1 <= to_ascii(calc_temp[27:24]); remainder <= calc_temp[23:0]; state <= S_CALC_D2; end
                S_CALC_D2: begin calc_temp = remainder * 4'd10; ascii_d2 <= to_ascii(calc_temp[27:24]); remainder <= calc_temp[23:0]; state <= S_CALC_D3; end
                S_CALC_D3: begin calc_temp = remainder * 4'd10; ascii_d3 <= to_ascii(calc_temp[27:24]); remainder <= calc_temp[23:0]; state <= S_CALC_D4; end
                S_CALC_D4: begin calc_temp = remainder * 4'd10; ascii_d4 <= to_ascii(calc_temp[27:24]); remainder <= calc_temp[23:0]; state <= S_CALC_D5; end
                S_CALC_D5: begin calc_temp = remainder * 4'd10; ascii_d5 <= to_ascii(calc_temp[27:24]); remainder <= calc_temp[23:0]; state <= S_CALC_D6; end
                S_CALC_D6: begin calc_temp = remainder * 4'd10; ascii_d6 <= to_ascii(calc_temp[27:24]); state <= S_SEND_SIGN; end
                
                S_SEND_SIGN: begin uart_tx_data <= char_sign; uart_tx_valid <= 1'b1; state <= S_WAIT_SIGN; end
                S_WAIT_SIGN: begin if (uart_tx_ready) begin uart_tx_valid <= 1'b0; state <= S_SEND_INT; end end
                
                S_SEND_INT: begin uart_tx_data <= ascii_int; uart_tx_valid <= 1'b1; state <= S_WAIT_INT; end
                S_WAIT_INT: begin if (uart_tx_ready) begin uart_tx_valid <= 1'b0; state <= S_SEND_DOT; end end
                
                S_SEND_DOT: begin uart_tx_data <= "."; uart_tx_valid <= 1'b1; state <= S_WAIT_DOT; end
                S_WAIT_DOT: begin if (uart_tx_ready) begin uart_tx_valid <= 1'b0; state <= S_SEND_D1; end end
                
                S_SEND_D1: begin uart_tx_data <= ascii_d1; uart_tx_valid <= 1'b1; state <= S_WAIT_D1; end
                S_WAIT_D1: begin if (uart_tx_ready) begin uart_tx_valid <= 1'b0; state <= S_SEND_D2; end end
                S_SEND_D2: begin uart_tx_data <= ascii_d2; uart_tx_valid <= 1'b1; state <= S_WAIT_D2; end
                S_WAIT_D2: begin if (uart_tx_ready) begin uart_tx_valid <= 1'b0; state <= S_SEND_D3; end end
                S_SEND_D3: begin uart_tx_data <= ascii_d3; uart_tx_valid <= 1'b1; state <= S_WAIT_D3; end
                S_WAIT_D3: begin if (uart_tx_ready) begin uart_tx_valid <= 1'b0; state <= S_SEND_D4; end end
                S_SEND_D4: begin uart_tx_data <= ascii_d4; uart_tx_valid <= 1'b1; state <= S_WAIT_D4; end
                S_WAIT_D4: begin if (uart_tx_ready) begin uart_tx_valid <= 1'b0; state <= S_SEND_D5; end end
                S_SEND_D5: begin uart_tx_data <= ascii_d5; uart_tx_valid <= 1'b1; state <= S_WAIT_D5; end
                S_WAIT_D5: begin if (uart_tx_ready) begin uart_tx_valid <= 1'b0; state <= S_SEND_D6; end end
                S_SEND_D6: begin uart_tx_data <= ascii_d6; uart_tx_valid <= 1'b1; state <= S_WAIT_D6; end
                S_WAIT_D6: begin if (uart_tx_ready) begin uart_tx_valid <= 1'b0; state <= S_SEND_CR; end end
                
                S_SEND_CR: begin uart_tx_data <= 8'd13; uart_tx_valid <= 1'b1; state <= S_WAIT_CR; end
                S_WAIT_CR: begin if (uart_tx_ready) begin uart_tx_valid <= 1'b0; state <= S_SEND_LF; end end
                
                S_SEND_LF: begin uart_tx_data <= 8'd10; uart_tx_valid <= 1'b1; state <= S_WAIT_LF; end
                S_WAIT_LF: begin if (uart_tx_ready) begin uart_tx_valid <= 1'b0; state <= S_IDLE; end end
                
                default: state <= S_IDLE;
            endcase
        end
    end
    
endmodule
