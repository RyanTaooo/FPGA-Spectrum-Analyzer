`timescale 1ns/1ps
// ---------------------------------------------------------------
// mag_to_height.v  —  scale one mag2 value to a 0..480 bar height.
//
//   mag2 spans a huge range (0 .. ~1e9), so a linear map would make
//   small bins invisible. A real display uses log (dB). Here we use a
//   simple approach for the first version: find the bit position of
//   the highest set bit (a cheap log2 approximation), scale that to
//   pixels. Each doubling of magnitude adds a fixed number of pixels
//   -> that's a log scale, which is what you want for audio.
//
//   height = clamp( (msb_position - FLOOR) * PX_PER_OCTAVE , 0, 480 )
// ---------------------------------------------------------------
module mag_to_height #(
    parameter MAG_W = 64,
    parameter V_ACTIVE = 480,
    parameter FLOOR = 10,           // ignore magnitudes below ~2^10 (noise)
    parameter PX_PER_OCTAVE = 24    // pixels added per power-of-2 in magnitude
)(
    input  wire signed [MAG_W-1:0] mag2,
    output reg  [9:0]              height
);
    integer i;
    reg [6:0] msb;    // position of highest set bit (0..63)
    reg [15:0] scaled;

    always @(*) begin
        // find highest set bit position
        msb = 0;
        for (i=0; i<MAG_W; i=i+1)
            if (mag2[i]) msb = i[6:0];

        if (msb <= FLOOR)
            height = 0;
        else begin
            scaled = (msb - FLOOR) * PX_PER_OCTAVE;
            height = (scaled > V_ACTIVE) ? V_ACTIVE[9:0] : scaled[9:0];
        end
    end
endmodule
