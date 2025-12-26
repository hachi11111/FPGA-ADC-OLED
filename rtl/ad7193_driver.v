//============================================================================
// Module:  ad7193_driver
// Description: SPI driver for AD7193 24-bit Sigma-Delta ADC
// Author:  hachi11111
// Date:    2024-12
//============================================================================

`timescale 1ns / 1ps

module ad7193_driver(
    input  wire        clk,
    input  wire        rst_n,
    input  wire        read_trigger,
    
    output reg         spi_cs,
    output reg         spi_sclk,
    input  wire        spi_miso,
    output reg         spi_mosi,
    
    output reg  [23:0] adc_data,
    output reg         data_valid,
    output reg  [3:0]  current_state
);

    // SPI clock divider (100MHz / 50 = 2MHz SPI clock)
    localparam SCLK_DIV = 8'd50;
    
    // State definitions
    localparam S_IDLE            = 4'd0;
    localparam S_RESET_CHIP      = 4'd1;
    localparam S_WAIT_RESET_DONE = 4'd2;
    localparam S_WRITE_MODE      = 4'd3;
    localparam S_WRITE_CONF      = 4'd4;
    localparam S_WAIT_TRIGGER    = 4'd5;
    localparam S_READ_CMD        = 4'd6;
    localparam S_READ_DATA       = 4'd7;
    localparam S_DONE            = 4'd8;
    
    localparam SPI_IDLE = 2'd0;
    localparam SPI_TX   = 2'd1;
    localparam SPI_RX   = 2'd2;
    
    reg [3:0]  state;
    reg [1:0]  spi_state;
    reg [7:0]  clk_counter;
    reg [7:0]  bit_counter;
    reg [39:0] shift_reg;
    reg        sclk_posedge;
    reg        sclk_negedge;
    
    reg        init_done;
    reg [15:0] valid_counter;
    reg [19:0] reset_wait_cnt;

    // AD7193 Register Configuration
    // Mode: Internal clock (Bit 19=1), FS=1 (4.8kHz)
    localparam [23:0] REG_MODE_VAL = 24'h080001;
    // Config: Bipolar (UnB=0), BUF=0, CH1 (Bit 8=1)
    localparam [23:0] REG_CONF_VAL = 24'h000100;

    // SPI clock generation
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            clk_counter  <= 8'd0;
            spi_sclk     <= 1'b1;
            sclk_posedge <= 1'b0;
            sclk_negedge <= 1'b0;
        end
        else if (spi_state != SPI_IDLE) begin
            sclk_posedge <= 1'b0;
            sclk_negedge <= 1'b0;
            
            if (clk_counter >= SCLK_DIV - 1) begin
                clk_counter <= 8'd0;
            end
            else begin
                clk_counter <= clk_counter + 1'b1;
            end
            
            if (clk_counter == (SCLK_DIV/2) - 1) begin
                spi_sclk     <= 1'b0;
                sclk_negedge <= 1'b1;
            end
            else if (clk_counter == SCLK_DIV - 1) begin
                spi_sclk     <= 1'b1;
                sclk_posedge <= 1'b1;
            end
        end
        else begin
            clk_counter <= 8'd0;
            spi_sclk    <= 1'b1;
        end
    end
    
    // Data valid signal generation
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            data_valid    <= 1'b0;
            valid_counter <= 16'd0;
        end
        else begin
            if (state == S_DONE && valid_counter == 16'd0) begin
                data_valid    <= 1'b1;
                valid_counter <= 16'd10000;
            end
            else if (valid_counter > 16'd0) begin
                valid_counter <= valid_counter - 1'b1;
                data_valid    <= 1'b1;
            end
            else begin
                data_valid <= 1'b0;
            end
        end
    end
    
    // Main state machine
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state          <= S_IDLE;
            spi_state      <= SPI_IDLE;
            spi_cs         <= 1'b1;
            spi_mosi       <= 1'b1;
            bit_counter    <= 8'd0;
            shift_reg      <= 40'd0;
            adc_data       <= 24'd0;
            init_done      <= 1'b0;
            current_state  <= 4'd0;
            reset_wait_cnt <= 20'd0;
        end
        else begin
            current_state <= state;
            
            case (state)
                S_IDLE: begin
                    spi_cs    <= 1'b1;
                    spi_mosi  <= 1'b1;
                    spi_state <= SPI_IDLE;
                    
                    if (!init_done)
                        state <= S_RESET_CHIP;
                    else
                        state <= S_WAIT_TRIGGER;
                end
                
                // Send 40 '1's to reset chip
                S_RESET_CHIP: begin
                    if (spi_state == SPI_IDLE) begin
                        spi_cs      <= 1'b0;
                        shift_reg   <= 40'hFFFFFFFFFF;
                        bit_counter <= 8'd40;
                        spi_state   <= SPI_TX;
                    end
                    else if (spi_state == SPI_TX) begin
                        if (sclk_negedge) begin
                            spi_mosi  <= shift_reg[39];
                            shift_reg <= {shift_reg[38:0], 1'b0};
                        end
                        else if (sclk_posedge) begin
                            if (bit_counter == 8'd1) begin
                                spi_state      <= SPI_IDLE;
                                spi_cs         <= 1'b1;
                                reset_wait_cnt <= 20'd0;
                                state          <= S_WAIT_RESET_DONE;
                            end
                            else
                                bit_counter <= bit_counter - 1'b1;
                        end
                    end
                end

                // Wait for reset to complete (~500us)
                S_WAIT_RESET_DONE: begin
                    reset_wait_cnt <= reset_wait_cnt + 1'b1;
                    if (reset_wait_cnt[19] == 1'b1)
                        state <= S_WRITE_MODE;
                end
                
                // Write mode register
                S_WRITE_MODE: begin
                    if (spi_state == SPI_IDLE) begin
                        spi_cs      <= 1'b0;
                        shift_reg   <= {8'h08, REG_MODE_VAL, 8'd0};
                        bit_counter <= 8'd32;
                        spi_state   <= SPI_TX;
                    end
                    else if (spi_state == SPI_TX) begin
                        if (sclk_negedge) begin
                            spi_mosi  <= shift_reg[39];
                            shift_reg <= {shift_reg[38:0], 1'b0};
                        end
                        else if (sclk_posedge) begin
                            if (bit_counter == 8'd1) begin
                                spi_state <= SPI_IDLE;
                                spi_cs    <= 1'b1;
                                state     <= S_WRITE_CONF;
                            end
                            else
                                bit_counter <= bit_counter - 1'b1;
                        end
                    end
                end
                
                // Write configuration register
                S_WRITE_CONF: begin
                    if (spi_state == SPI_IDLE) begin
                        spi_cs      <= 1'b0;
                        shift_reg   <= {8'h10, REG_CONF_VAL, 8'd0};
                        bit_counter <= 8'd32;
                        spi_state   <= SPI_TX;
                    end
                    else if (spi_state == SPI_TX) begin
                        if (sclk_negedge) begin
                            spi_mosi  <= shift_reg[39];
                            shift_reg <= {shift_reg[38:0], 1'b0};
                        end
                        else if (sclk_posedge) begin
                            if (bit_counter == 8'd1) begin
                                spi_state <= SPI_IDLE;
                                spi_cs    <= 1'b1;
                                init_done <= 1'b1;
                                state     <= S_WAIT_TRIGGER;
                            end
                            else
                                bit_counter <= bit_counter - 1'b1;
                        end
                    end
                end
                
                // Wait for read trigger
                S_WAIT_TRIGGER: begin
                    spi_cs   <= 1'b1;
                    spi_mosi <= 1'b1;
                    if (read_trigger && valid_counter == 16'd0)
                        state <= S_READ_CMD;
                end
                
                // Send read command
                S_READ_CMD: begin
                    if (spi_state == SPI_IDLE) begin
                        spi_cs      <= 1'b0;
                        shift_reg   <= {32'h58000000, 8'd0};
                        bit_counter <= 8'd8;
                        spi_state   <= SPI_TX;
                    end
                    else if (spi_state == SPI_TX) begin
                        if (sclk_negedge) begin
                            spi_mosi  <= shift_reg[39];
                            shift_reg <= {shift_reg[38:0], 1'b0};
                        end
                        else if (sclk_posedge) begin
                            if (bit_counter == 8'd1) begin
                                spi_state   <= SPI_RX;
                                bit_counter <= 8'd24;
                                shift_reg   <= 40'd0;
                            end
                            else
                                bit_counter <= bit_counter - 1'b1;
                        end
                    end
                    else if (spi_state == SPI_RX) begin
                        state <= S_READ_DATA;
                    end
                end
                
                // Read 24-bit data
                S_READ_DATA: begin
                    if (spi_state == SPI_RX) begin
                        if (sclk_negedge) begin
                            spi_mosi <= 1'b0;
                        end
                        else if (sclk_posedge) begin
                            shift_reg <= {shift_reg[38:0], spi_miso};
                            
                            if (bit_counter == 8'd1) begin
                                spi_state <= SPI_IDLE;
                                spi_cs    <= 1'b1;
                                adc_data  <= {shift_reg[22:0], spi_miso};
                                state     <= S_DONE;
                            end
                            else
                                bit_counter <= bit_counter - 1'b1;
                        end
                    end
                end
                
                S_DONE: begin
                    state <= S_WAIT_TRIGGER;
                end
                
                default: state <= S_IDLE;
            endcase
        end
    end

endmodule
