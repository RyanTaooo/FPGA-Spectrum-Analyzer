`timescale 1ns/1ps
// ---------------------------------------------------------------
// async_fifo.v  —  dual-clock (asynchronous) FIFO
//
//   A queue that safely passes multi-bit DATA from a WRITE clock
//   domain to a READ clock domain. This is THE bridge between your
//   ADC sampling domain and your display pixel domain.
//
//   How it stays safe across the two clocks:
//     - data lives in a dual-port RAM (write side and read side each
//       have their own address).
//     - each side tracks its position with a pointer.
//     - to know if the FIFO is full/empty, each side must see the
//       OTHER side's pointer. A pointer is multi-bit, so we convert it
//       to GRAY CODE (only one bit changes at a time) before crossing,
//       then synchronize it with a 2-flop synchronizer. Gray code means
//       that even if the crossing catches a mid-change value, it's only
//       ever off by that one bit -> never a wildly wrong count.
//
//   DEPTH must be a power of two.
// ---------------------------------------------------------------
module async_fifo #(
    parameter WIDTH = 10,       // data width (10-bit ADC samples)
    parameter DEPTH = 16        // number of slots (power of 2)
)(
    // write domain
    input  wire              wr_clk,
    input  wire              wr_rst,
    input  wire              wr_en,
    input  wire [WIDTH-1:0]  wr_data,
    output wire              full,
    // read domain
    input  wire              rd_clk,
    input  wire              rd_rst,
    input  wire              rd_en,
    output reg  [WIDTH-1:0]  rd_data,
    output wire              empty
);
    localparam AW = $clog2(DEPTH);   // address width

    // storage
    reg [WIDTH-1:0] mem [0:DEPTH-1];

    // binary and gray pointers, one extra bit for full/empty distinction
    reg [AW:0] wr_ptr_bin, wr_ptr_gray;
    reg [AW:0] rd_ptr_bin, rd_ptr_gray;

    // synchronized copies of the other domain's gray pointer
    reg [AW:0] wr_ptr_gray_sync1, wr_ptr_gray_sync2;  // wr ptr seen in rd domain
    reg [AW:0] rd_ptr_gray_sync1, rd_ptr_gray_sync2;  // rd ptr seen in wr domain

    // binary -> gray: g = b ^ (b >> 1)
    function [AW:0] bin2gray(input [AW:0] b);
        bin2gray = b ^ (b >> 1);
    endfunction

    // ---------- WRITE DOMAIN ----------
    wire [AW:0] wr_ptr_bin_next  = wr_ptr_bin + (wr_en & ~full);
    wire [AW:0] wr_ptr_gray_next = bin2gray(wr_ptr_bin_next);

    always @(posedge wr_clk) begin
        if (wr_rst) begin
            wr_ptr_bin  <= 0;
            wr_ptr_gray <= 0;
        end else begin
            if (wr_en & ~full)
                mem[wr_ptr_bin[AW-1:0]] <= wr_data;   // store
            wr_ptr_bin  <= wr_ptr_bin_next;
            wr_ptr_gray <= wr_ptr_gray_next;
        end
    end

    // bring read pointer into write domain (2-flop sync)
    always @(posedge wr_clk) begin
        if (wr_rst) begin
            rd_ptr_gray_sync1 <= 0;
            rd_ptr_gray_sync2 <= 0;
        end else begin
            rd_ptr_gray_sync1 <= rd_ptr_gray;
            rd_ptr_gray_sync2 <= rd_ptr_gray_sync1;
        end
    end

    // full when next write gray == read gray with top two bits inverted
    assign full = (wr_ptr_gray_next ==
                   {~rd_ptr_gray_sync2[AW:AW-1], rd_ptr_gray_sync2[AW-2:0]});

    // ---------- READ DOMAIN ----------
    wire [AW:0] rd_ptr_bin_next  = rd_ptr_bin + (rd_en & ~empty);
    wire [AW:0] rd_ptr_gray_next = bin2gray(rd_ptr_bin_next);

    always @(posedge rd_clk) begin
        if (rd_rst) begin
            rd_ptr_bin  <= 0;
            rd_ptr_gray <= 0;
            rd_data     <= 0;
        end else begin
            if (rd_en & ~empty)
                rd_data <= mem[rd_ptr_bin[AW-1:0]];   // fetch
            rd_ptr_bin  <= rd_ptr_bin_next;
            rd_ptr_gray <= rd_ptr_gray_next;
        end
    end

    // bring write pointer into read domain (2-flop sync)
    always @(posedge rd_clk) begin
        if (rd_rst) begin
            wr_ptr_gray_sync1 <= 0;
            wr_ptr_gray_sync2 <= 0;
        end else begin
            wr_ptr_gray_sync1 <= wr_ptr_gray;
            wr_ptr_gray_sync2 <= wr_ptr_gray_sync1;
        end
    end

    // empty when read gray == synchronized write gray
    assign empty = (rd_ptr_gray == wr_ptr_gray_sync2);

endmodule
