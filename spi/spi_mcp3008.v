`timescale 1ns/1ps
// ---------------------------------------------------------------
// spi_mcp3008.v  —  SPI master for the MCP3008 10-bit ADC
//
//   MCP3008 transaction (single-ended, MSB-first):
//     CS low, then on MOSI:  START(1), SGL(1), D2 D1 D0 (channel)
//     then the chip returns on MISO: one null bit (0), then
//     10 result bits (B9..B0), MSB first.  CS high to end.
//
//   This master drives SCLK at (system clock / (2*CLK_DIV)).
//   Result appears in adc_data[9:0], valid for one cycle when done=1.
// ---------------------------------------------------------------
module spi_mcp3008 #(
    parameter CLK_DIV = 4          // SCLK = clk / (2*CLK_DIV). Keep SCLK
                                   // under ~1-2 MHz for the real chip.
)(
    input  wire       clk,
    input  wire       rst,         // synchronous, active high
    input  wire       start,       // pulse high 1 cycle to begin a read
    input  wire [2:0] channel,     // which ADC channel (0..7)
    output reg        cs_n,        // chip select, active LOW
    output reg        sclk,        // SPI clock to the ADC
    output reg        mosi,        // master -> ADC (command bits)
    input  wire       miso,        // ADC -> master (result bits)
    output reg  [9:0] adc_data,    // 10-bit conversion result
    output reg        busy,        // high during a transaction
    output reg        done         // pulses high 1 cycle when adc_data valid
);

    // ---- states ----
    localparam IDLE     = 3'd0;
    localparam START_TX = 3'd1;   // CS goes low, prep first bit
    localparam TRANSFER = 3'd2;   // clock the bits in/out
    localparam FINISH   = 3'd3;   // CS high, present result

    reg [2:0] state;

    // total SCLK bits in one transaction:
    //   5 command bits (start, sgl, 3 channel) that we drive on MOSI
    // + 1 null bit + 10 data bits that we read on MISO
    // The MCP3008 aligns so that after the 5 command bits, the next
    // falling edges clock out the null + 10 data bits. We simply run
    // enough SCLK cycles and sample MISO on the back half.
    localparam TOTAL_BITS = 17;   // 5 command + 1 null + ... we read 17 rising edges

    reg [4:0] bit_cnt;            // counts SCLK periods (0..TOTAL_BITS)
    reg [$clog2(CLK_DIV):0] div_cnt;  // divides system clock down to SCLK
    reg [4:0] command;           // {start=1, sgl=1, channel[2:0]}
    reg [16:0] rx_shift;         // shifts in everything the chip sends

    always @(posedge clk) begin
        if (rst) begin
            state    <= IDLE;
            cs_n     <= 1'b1;    // deselected
            sclk     <= 1'b0;
            mosi     <= 1'b0;
            adc_data <= 10'd0;
            busy     <= 1'b0;
            done     <= 1'b0;
            bit_cnt  <= 0;
            div_cnt  <= 0;
            rx_shift <= 0;
        end else begin
            done <= 1'b0;        // default; FINISH pulses it

            case (state)

            // ---------- IDLE ----------
            IDLE: begin
                cs_n    <= 1'b1;
                sclk    <= 1'b0;
                busy    <= 1'b0;
                div_cnt <= 0;
                bit_cnt <= 0;
                if (start) begin
                    // build the 5-bit command: start=1, single-ended=1, channel
                    command  <= {1'b1, 1'b1, channel};
                    rx_shift <= 0;
                    busy     <= 1'b1;
                    state    <= START_TX;
                end
            end

            // ---------- START_TX ----------
            // Pull CS low and place the first command bit on MOSI before
            // the first SCLK rising edge.
            START_TX: begin
                cs_n <= 1'b0;              // select the chip
                sclk <= 1'b0;
                mosi <= command[4];        // MSB of command first (the start bit)
                div_cnt <= 0;
                bit_cnt <= 0;
                state   <= TRANSFER;
            end

            // ---------- TRANSFER ----------
            // Generate SCLK by toggling every CLK_DIV system cycles.
            //   - Drive MOSI on the falling edge (chip samples on rising).
            //   - Sample MISO on the rising edge (chip drives on falling).
            TRANSFER: begin
                if (div_cnt < CLK_DIV-1) begin
                    div_cnt <= div_cnt + 1'b1;
                end else begin
                    div_cnt <= 0;
                    sclk    <= ~sclk;          // toggle SCLK

                    if (~sclk) begin
                        // this toggle makes SCLK go 0->1 : RISING edge.
                        // sample MISO here.
                        rx_shift <= {rx_shift[15:0], miso};
                    end else begin
                        // this toggle makes SCLK go 1->0 : FALLING edge.
                        // advance to next command bit on MOSI.
                        // command bits go out on the first 5 falling edges;
                        // after that MOSI is don't-care.
                        bit_cnt <= bit_cnt + 1'b1;
                        if (bit_cnt < 4)
                            mosi <= command[3 - bit_cnt];  // next command bit
                        else
                            mosi <= 1'b0;

                        if (bit_cnt == TOTAL_BITS-1) begin
                            state <= FINISH;
                        end
                    end
                end
            end

            // ---------- FINISH ----------
            FINISH: begin
                cs_n     <= 1'b1;                 // deselect
                sclk     <= 1'b0;
                busy     <= 1'b0;
                adc_data <= rx_shift[9:0];        // last 10 bits shifted in
                done     <= 1'b1;
                state    <= IDLE;
            end

            default: state <= IDLE;

            endcase
        end
    end
endmodule
