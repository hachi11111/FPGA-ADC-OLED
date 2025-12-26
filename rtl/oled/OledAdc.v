//============================================================================
// Module:  OledAdc
// Description: OLED display controller for ADC data visualization
// Author:  hachi11111
// Date:    2024-12
//============================================================================

`timescale 1ns / 1ps

module OledAdc(
    input  wire        CLK,
    input  wire        RST,
    input  wire        EN,
    output wire        CS,
    output wire        SDO,
    output wire        SCLK,
    output wire        DC,
    output wire        FIN,
    
    input  wire [31:0] FREQ_X10,
    input  wire [23:0] VPP_DATA,
    input  wire [7:0]  LIGHT_DATA,
    input  wire        DATA_VALID
);

    // Internal signals
    wire       temp_spi_fin, temp_delay_fin;
    reg        temp_spi_en, temp_delay_en, temp_dc, temp_fin;
    reg [7:0]  temp_spi_data;
    reg [11:0] temp_delay_ms;
    
    assign DC  = temp_dc;
    assign FIN = temp_fin;
    
    wire internal_cs;
    assign CS = internal_cs;

    SpiCtrl SPI_U (
        .CLK(CLK), .RST(RST), .SPI_EN(temp_spi_en), .SPI_DATA(temp_spi_data),
        .CS(internal_cs), .SDO(SDO), .SCLK(SCLK), .SPI_FIN(temp_spi_fin)
    );
    
    Delay DLY_U (
        .CLK(CLK), .RST(RST), .DELAY_MS(temp_delay_ms),
        .DELAY_EN(temp_delay_en), .DELAY_FIN(temp_delay_fin)
    );

    // Character ROM
    reg  [10:0] font_addr;
    wire [7:0]  font_dout;

    blk_mem_gen_0 CHAR_LIB_COMP (
        .clka(CLK),
        .ena(1'b0),
        .wea(1'b0),
        .addra(11'h000),
        .dina(8'h00),
        .clkb(CLK),
        .addrb(font_addr),
        .doutb(font_dout)
    );

    // Screen buffer: 3 rows x 16 characters
    reg [7:0] screen_mem [0:2][0:15];
    
    // Digit to ASCII conversion
    function [7:0] to_ascii;
        input [3:0] digit;
        begin
            to_ascii = 8'h30 + digit;
        end
    endfunction

    // Screen buffer update
    integer i, j;
    
    always @(posedge CLK) begin
        if (RST) begin
            for (i = 0; i < 3; i = i + 1)
                for (j = 0; j < 16; j = j + 1)
                    screen_mem[i][j] <= 8'h20;
        end
        else if (DATA_VALID) begin
            // Row 0: "F: 1234.5 Hz"
            screen_mem[0][0]  <= "F";
            screen_mem[0][1]  <= ":";
            screen_mem[0][2]  <= " ";
            screen_mem[0][3]  <= to_ascii((FREQ_X10 / 10000) % 10);
            screen_mem[0][4]  <= to_ascii((FREQ_X10 / 1000) % 10);
            screen_mem[0][5]  <= to_ascii((FREQ_X10 / 100) % 10);
            screen_mem[0][6]  <= to_ascii((FREQ_X10 / 10) % 10);
            screen_mem[0][7]  <= ".";
            screen_mem[0][8]  <= to_ascii(FREQ_X10 % 10);
            screen_mem[0][9]  <= " ";
            screen_mem[0][10] <= "H";
            screen_mem[0][11] <= "z";
            
            // Row 1: "P: x.xxxx V"
            screen_mem[1][0] <= "P";
            screen_mem[1][1] <= ":";
            screen_mem[1][2] <= " ";
            screen_mem[1][3] <= to_ascii((VPP_DATA * 32'd5) >> 24);
            screen_mem[1][4] <= ".";
            screen_mem[1][5] <= to_ascii((((VPP_DATA * 32'd5) & 24'hFFFFFF) * 32'd10) >> 24);
            screen_mem[1][6] <= to_ascii((((((VPP_DATA * 32'd5) & 24'hFFFFFF) * 32'd10) & 24'hFFFFFF) * 32'd10) >> 24);
            screen_mem[1][7] <= to_ascii((((((((VPP_DATA * 32'd5) & 24'hFFFFFF) * 32'd10) & 24'hFFFFFF) * 32'd10) & 24'hFFFFFF) * 32'd10) >> 24);
            screen_mem[1][8] <= to_ascii((((((((((VPP_DATA * 32'd5) & 24'hFFFFFF) * 32'd10) & 24'hFFFFFF) * 32'd10) & 24'hFFFFFF) * 32'd10) & 24'hFFFFFF) * 32'd10) >> 24);
            screen_mem[1][9] <= " ";
            screen_mem[1][10] <= "V";

            // Row 2: "L: xxx"
            screen_mem[2][0] <= "L";
            screen_mem[2][1] <= ":";
            screen_mem[2][2] <= " ";
            screen_mem[2][3] <= to_ascii(LIGHT_DATA / 100);
            screen_mem[2][4] <= to_ascii((LIGHT_DATA % 100) / 10);
            screen_mem[2][5] <= to_ascii(LIGHT_DATA % 10);
            for (j = 6; j < 16; j = j + 1)
                screen_mem[2][j] <= 8'h20;
        end
    end

    // Display state machine
    reg [4:0] state;
    reg [4:0] after_state;
    reg [2:0] page_idx;
    reg [3:0] char_idx;
    reg [2:0] col_idx;

    localparam IDLE      = 5'd0,
               SET_PAGE  = 5'd1,
               SET_COL_L = 5'd2,
               SET_COL_H = 5'd3,
               READ_RAM  = 5'd4,
               WAIT_RAM  = 5'd5,
               SEND_SPI  = 5'd6,
               WAIT_SPI  = 5'd7,
               NEXT_COL  = 5'd8,
               NEXT_CHAR = 5'd9,
               NEXT_PAGE = 5'd10,
               DELAY     = 5'd11;

    always @(posedge CLK) begin
        if (RST) begin
            state       <= IDLE;
            temp_spi_en <= 0;
            temp_dc     <= 0;
            page_idx    <= 0;
            char_idx    <= 0;
            col_idx     <= 0;
            font_addr   <= 0;
        end
        else begin
            case (state)
                IDLE: begin
                    if (EN) begin
                        page_idx <= 0;
                        state    <= SET_PAGE;
                    end
                end

                SET_PAGE: begin
                    temp_dc       <= 0;
                    temp_spi_data <= 8'hB0 + page_idx;
                    temp_spi_en   <= 1;
                    after_state   <= SET_COL_L;
                    state         <= WAIT_SPI;
                end

                SET_COL_L: begin
                    temp_dc       <= 0;
                    temp_spi_data <= 8'h00;
                    temp_spi_en   <= 1;
                    after_state   <= SET_COL_H;
                    state         <= WAIT_SPI;
                end

                SET_COL_H: begin
                    temp_dc       <= 0;
                    temp_spi_data <= 8'h10;
                    temp_spi_en   <= 1;
                    char_idx      <= 0;
                    col_idx       <= 0;
                    after_state   <= READ_RAM;
                    state         <= WAIT_SPI;
                end

                READ_RAM: begin
                    font_addr <= {screen_mem[page_idx][char_idx], col_idx};
                    state     <= WAIT_RAM;
                end

                WAIT_RAM: begin
                    state <= SEND_SPI;
                end

                SEND_SPI: begin
                    temp_dc       <= 1;
                    temp_spi_data <= font_dout;
                    temp_spi_en   <= 1;
                    after_state   <= NEXT_COL;
                    state         <= WAIT_SPI;
                end

                WAIT_SPI: begin
                    if (temp_spi_fin) begin
                        temp_spi_en <= 0;
                        state       <= after_state;
                    end
                end

                NEXT_COL: begin
                    if (col_idx < 7) begin
                        col_idx <= col_idx + 1;
                        state   <= READ_RAM;
                    end
                    else begin
                        col_idx <= 0;
                        state   <= NEXT_CHAR;
                    end
                end

                NEXT_CHAR: begin
                    if (char_idx < 15) begin
                        char_idx <= char_idx + 1;
                        state    <= READ_RAM;
                    end
                    else begin
                        state <= NEXT_PAGE;
                    end
                end

                NEXT_PAGE: begin
                    if (page_idx < 2) begin
                        page_idx <= page_idx + 1;
                        state    <= SET_PAGE;
                    end
                    else begin
                        temp_delay_ms <= 12'd200;
                        temp_delay_en <= 1;
                        state         <= DELAY;
                    end
                end

                DELAY: begin
                    if (temp_delay_fin) begin
                        temp_delay_en <= 0;
                        page_idx      <= 0;
                        state         <= SET_PAGE;
                    end
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule
