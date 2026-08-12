`timescale 1ns/1ps
// ---------------------------------------------------------------
// spectrum_render.v  —  turns 16 bar heights into RGB pixels.
//   Drop-in replacement for test_pattern.v. Same (x,y,visible) in,
//   RGB out — the video timing generator never changes.
//
//   Screen 640x480, 16 bars -> 40 px per bar.
//   A pixel lights if y is below the top of its bar (drawn bottom-up).
//   bar_height[b] is precomputed (0..480) from the filterbank magnitude.
// ---------------------------------------------------------------
module spectrum_render #(
    parameter NBINS   = 16,
    parameter H_ACTIVE = 640,
    parameter V_ACTIVE = 480,
    parameter BAR_W    = 40,      // 640/16
    parameter HEIGHT_W = 10       // enough for 0..480
)(
    input  wire        visible,
    input  wire [9:0]  x,
    input  wire [9:0]  y,
    // 16 bar heights packed into one bus: heights[(b+1)*HEIGHT_W-1 -: HEIGHT_W]
    input  wire [NBINS*HEIGHT_W-1:0] heights,
    output reg  [3:0]  red,
    output reg  [3:0]  green,
    output reg  [3:0]  blue
);
    // which bar this pixel column belongs to: x / 40
    wire [3:0] bar = x[9:0] / BAR_W;

    // extract that bar's height from the packed bus
    wire [HEIGHT_W-1:0] this_height = heights[bar*HEIGHT_W +: HEIGHT_W];

    // the bar occupies the bottom `this_height` pixels:
    // lit when y >= (V_ACTIVE - this_height)
    wire in_bar = (y >= (V_ACTIVE - this_height));

    // a thin gap between bars looks cleaner: dark last 2 px of each bar cell
    wire [9:0] x_in_bar = x[9:0] - (bar * BAR_W);
    wire gap = (x_in_bar >= BAR_W-2);

    always @(*) begin
        if (!visible) begin
            red=0; green=0; blue=0;
        end else if (in_bar && !gap) begin
            // color by height: taller = warmer (green->yellow->red feel)
            red   = (this_height > 320) ? 4'hF : (this_height > 160) ? 4'hF : 4'h2;
            green = (this_height > 320) ? 4'h2 : 4'hF;
            blue  = 4'h1;
        end else begin
            red=0; green=0; blue=0;   // background
        end
    end
endmodule
