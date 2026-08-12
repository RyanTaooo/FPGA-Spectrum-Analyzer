`timescale 1ns/1ps
// ---------------------------------------------------------------
// synchronizer.v  —  2-flop synchronizer for a single-bit signal
//
//   Problem: a signal generated in one clock domain, if fed directly
//   into a flip-flop clocked by a DIFFERENT clock, can arrive right at
//   the clock edge and drive that flop METASTABLE (stuck between 0 and
//   1 briefly, unpredictable).
//
//   Fix: pass it through TWO flip-flops in series in the destination
//   domain. If the first goes metastable, it almost always settles
//   before the second samples it, so the second output is clean.
//
//   Use this for single-bit control/status signals crossing domains.
//   (Multi-bit data needs a FIFO or gray-code, not this.)
// ---------------------------------------------------------------
module synchronizer (
    input  wire dest_clk,   // clock of the DESTINATION domain
    input  wire rst,
    input  wire async_in,   // signal from the SOURCE domain (unsafe)
    output wire sync_out     // safe to use in the destination domain
);
    reg flop1, flop2;

    always @(posedge dest_clk) begin
        if (rst) begin
            flop1 <= 1'b0;
            flop2 <= 1'b0;
        end else begin
            flop1 <= async_in;   // may go metastable here...
            flop2 <= flop1;      // ...but settles by the time flop2 samples it
        end
    end

    assign sync_out = flop2;     // the clean, synchronized output
endmodule
