`timescale 1ns/1ps
// ---------------------------------------------------------------
// analyzer_top.v  —  full spectrum analyzer datapath (sim-level)
//
//   filterbank (samples -> 16 mag2)  ->  mag_to_height (x16)
//   -> packed heights bus -> spectrum_render (heights -> pixels)
//
//   This is the whole analyzer minus the physical I/O (SPI front-end
//   feeding samples, video timing generating x/y, HDMI output stage).
//   Those are the already-built modules that bolt onto each end.
// ---------------------------------------------------------------
module analyzer_top #(
    parameter NBINS = 16,
    parameter MAG_W = 64,
    parameter HEIGHT_W = 10
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        start,
    input  wire        sample_valid,
    input  wire signed [15:0] sample,
    output wire        done,
    // for the display side
    input  wire        visible,
    input  wire [9:0]  x,
    input  wire [9:0]  y,
    output wire [3:0]  red,
    output wire [3:0]  green,
    output wire [3:0]  blue
);
    // --- filterbank produces mag2[0..15] internally; expose via hierarchy ---
    filterbank #(.NBINS(NBINS)) fb (
        .clk(clk), .rst(rst), .start(start),
        .sample_valid(sample_valid), .sample(sample), .done(done)
    );

    // --- convert each mag2 to a height, pack into one bus ---
    wire [NBINS*HEIGHT_W-1:0] heights;
    genvar b;
    generate
        for (b=0; b<NBINS; b=b+1) begin : scale
            mag_to_height #(.MAG_W(MAG_W)) m2h (
                .mag2(fb.mag2[b]),
                .height(heights[b*HEIGHT_W +: HEIGHT_W])
            );
        end
    endgenerate

    // --- render bars ---
    spectrum_render #(.NBINS(NBINS), .HEIGHT_W(HEIGHT_W)) render (
        .visible(visible), .x(x), .y(y),
        .heights(heights),
        .red(red), .green(green), .blue(blue)
    );
endmodule
