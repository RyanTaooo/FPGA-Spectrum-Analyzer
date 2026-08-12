`timescale 1ns/1ps
// ---------------------------------------------------------------
// uart_tx.v  —  UART transmitter (8N1) built as an FSM
//   8 data bits, No parity, 1 stop bit.  LSB sent first.
//   Line idles HIGH; a START bit is LOW.
// ---------------------------------------------------------------
module uart_tx #(
    parameter CLKS_PER_BIT = 10   // clock cycles per bit period.
                                  // small here so the sim waveform is
                                  // easy to read. real value later =
                                  // clk_freq / baud_rate.
)(
    input  wire       clk,
    input  wire       rst,        // synchronous reset, active high
    input  wire       tx_start,   // pulse high 1 cycle to begin a byte
    input  wire [7:0] tx_data,    // the byte to send
    output reg        tx,         // serial output line
    output reg        tx_busy,    // high while a byte is in flight
    output reg        tx_done     // pulses high 1 cycle when byte finishes
);

    // ---- state encoding ----
    localparam IDLE  = 2'd0;
    localparam START = 2'd1;
    localparam DATA  = 2'd2;
    localparam STOP  = 2'd3;

    reg [1:0] state;
    reg [$clog2(CLKS_PER_BIT)-1:0] clk_count; // times out each bit period
    reg [2:0] bit_index;   // which data bit is on the wire (0..7)
    reg [7:0] data_reg;    // latched copy of tx_data

    always @(posedge clk) begin
        if (rst) begin
            state     <= IDLE;
            tx        <= 1'b1;    // line idles high
            tx_busy   <= 1'b0;
            tx_done   <= 1'b0;
            clk_count <= 0;
            bit_index <= 0;
        end else begin
            tx_done <= 1'b0;      // default low; individual state pulses it high

            case (state)

            // ---------- IDLE  (worked for you — study this) ----------
            IDLE: begin
                tx        <= 1'b1;         // hold line high
                tx_busy   <= 1'b0;
                clk_count <= 0;
                bit_index <= 0;
                if (tx_start) begin
                    data_reg <= tx_data;   // latch the byte to send
                    tx_busy  <= 1'b1;
                    state    <= START;
                end
            end

            // ---------- START  (worked for you — note the timing pattern) --
            START: begin
                tx <= 1'b0;
                if (clk_count < CLKS_PER_BIT-1) begin
                    clk_count <= clk_count + 1'b1;   // still inside this bit period
                end else begin
                    clk_count <= 0;                  // period done, reset counter
                    state     <= DATA;               // move on
                end
            end

            // ---------- DATA  (YOUR TURN) ----------
            DATA: begin
                tx <= data_reg[bit_index];               // put current bit on the wire
                if (clk_count < CLKS_PER_BIT-1) begin
                    clk_count <= clk_count + 1'b1;       // hold this bit
                end else begin
                    clk_count <= 0;                      // bit period done
                    if (bit_index < 7) begin
                        bit_index <= bit_index + 1'b1;   // more bits to send, stay here
                    end else begin
                        state <= STOP;                   // sent all 8, move on
                    end
                end
            end

            // ---------- STOP  (YOUR TURN) ----------
            STOP: begin
                tx <= 1'b1;                              // stop bit = high
                if (clk_count < CLKS_PER_BIT-1) begin
                    clk_count <= clk_count + 1'b1;       // hold the stop bit
                end else begin
                    clk_count <= 0;
                    tx_done   <= 1'b1;                   // pulse "done" for one cycle
                    tx_busy   <= 1'b0;
                    state     <= IDLE;                   // back to idle
                end
            end

            default: state <= IDLE;

            endcase
        end
    end
endmodule
