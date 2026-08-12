`timescale 1ns/1ps
// ---------------------------------------------------------------
// goertzel_bin.v  —  one Goertzel filter = one frequency bin
//
//   Measures how much energy the incoming N-sample block contains
//   at one target frequency (bin k). This is one bar of the spectrum.
//   Sixteen of these (time-shared) = the filterbank.
//
//   Fixed-point: Q?.FRAC. A real value v is the integer round(v*2^FRAC).
//   Multiply two such values -> shift right FRAC to rescale.
//
//   Per sample:  s0 = x + (coeff*s1 >> FRAC) - s2 ;  s2<=s1 ; s1<=s0
//   After N samples:  mag2 = s1^2 + s2^2 - (coeff*s1*s2 >> FRAC)
// ---------------------------------------------------------------
module goertzel_bin #(
    parameter FRAC       = 12,
    parameter N          = 32,
    parameter DATA_W     = 16,   // input sample width (signed)
    parameter COEFF_W    = 16,   // coefficient width (signed)
    parameter STATE_W    = 32,   // state width (signed) - headroom for growth
    parameter MAG_W      = 64    // magnitude^2 width (signed)
)(
    input  wire                     clk,
    input  wire                     rst,
    input  wire                     start,      // pulse: begin a fresh block
    input  wire                     sample_valid,
    input  wire signed [DATA_W-1:0] sample,     // one input sample (Q.FRAC)
    input  wire signed [COEFF_W-1:0] coeff,     // 2*cos(2*pi*k/N) in Q.FRAC
    output reg                      done,       // pulses when mag2 valid
    output reg  signed [MAG_W-1:0]  mag2        // |bin|^2, scaled by 2^(2*FRAC)
);
    reg signed [STATE_W-1:0] s1, s2;
    reg [$clog2(N+1)-1:0]    count;
    reg                      running;

    // wide product for coeff*s1 (COEFF_W + STATE_W bits)
    wire signed [COEFF_W+STATE_W-1:0] coeff_s1 = coeff * s1;
    // rescaled back to Q.FRAC
    wire signed [STATE_W-1:0] coeff_s1_scaled = coeff_s1 >>> FRAC;
    // next state
    wire signed [STATE_W-1:0] s0 = sample + coeff_s1_scaled - s2;

    always @(posedge clk) begin
        if (rst) begin
            s1 <= 0; s2 <= 0; count <= 0;
            running <= 0; done <= 0; mag2 <= 0;
        end else begin
            done <= 0;

            if (start) begin
                s1 <= 0; s2 <= 0; count <= 0;
                running <= 1;
            end else if (running && sample_valid) begin
                s1 <= s0;
                s2 <= s1;
                count <= count + 1'b1;

                if (count == N-1) begin
                    running <= 0;
                    // compute magnitude^2 using the just-updated states.
                    // Note: after this cycle s1=s0,s2=old_s1. We compute from
                    // those next-cycle values below via a registered stage.
                end
            end
        end
    end

    // magnitude computation stage: when the block just finished, s1/s2 hold
    // the final states on the NEXT cycle. Detect the finish and compute.
    reg finish_d;
    always @(posedge clk) begin
        if (rst) finish_d <= 0;
        else finish_d <= (running && sample_valid && (count == N-1));
    end

    // products for magnitude (computed from final s1,s2)
    wire signed [2*STATE_W-1:0] s1sq = s1 * s1;
    wire signed [2*STATE_W-1:0] s2sq = s2 * s2;
    wire signed [COEFF_W+STATE_W-1:0] c_s1 = coeff * s1;
    wire signed [COEFF_W+STATE_W-1:0] c_s1_sc = c_s1 >>> FRAC;
    wire signed [2*STATE_W-1:0] cross = c_s1_sc * s2;

    always @(posedge clk) begin
        if (finish_d) begin
            mag2 <= s1sq + s2sq - cross;
            done <= 1'b1;
        end
    end
endmodule
