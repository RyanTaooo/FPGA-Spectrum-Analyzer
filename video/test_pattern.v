`timescale 1ns/1ps
// ---------------------------------------------------------------
// test_pattern.v  —  turns (x,y) + visible into RGB.
//   This is where the picture comes from. Swap this module's guts
//   later to draw an oscilloscope trace, spectrum bars, etc.
//
//   Pattern here: 8 vertical color bars across the screen.
//   Each color channel is 4 bits (Tang Nano HDMI is commonly RGB444
//   or higher; adjust widths to your output stage).
// ---------------------------------------------------------------
module test_pattern (
    input  wire        visible,
    input  wire [9:0]  x,
    input  wire [9:0]  y,
    output reg  [3:0]  red,
    output reg  [3:0]  green,
    output reg  [3:0]  blue
);
    // 640 / 8 bars = 80 px each. Divide x by 80 to get bar index 0..7.
    wire [2:0] bar = (x < 80)  ? 3'd0 :
                     (x < 160) ? 3'd1 :
                     (x < 240) ? 3'd2 :
                     (x < 320) ? 3'd3 :
                     (x < 400) ? 3'd4 :
                     (x < 480) ? 3'd5 :
                     (x < 560) ? 3'd6 : 3'd7;

    always @(*) begin
        if (!visible) begin
            red = 0; green = 0; blue = 0;   // outside visible area MUST be black
        end else begin
            case (bar)
                3'd0: begin red=4'hF; green=4'hF; blue=4'hF; end // white
                3'd1: begin red=4'hF; green=4'hF; blue=4'h0; end // yellow
                3'd2: begin red=4'h0; green=4'hF; blue=4'hF; end // cyan
                3'd3: begin red=4'h0; green=4'hF; blue=4'h0; end // green
                3'd4: begin red=4'hF; green=4'h0; blue=4'hF; end // magenta
                3'd5: begin red=4'hF; green=4'h0; blue=4'h0; end // red
                3'd6: begin red=4'h0; green=4'h0; blue=4'hF; end // blue
                3'd7: begin red=4'h0; green=4'h0; blue=4'h0; end // black
            endcase
        end
    end
endmodule
