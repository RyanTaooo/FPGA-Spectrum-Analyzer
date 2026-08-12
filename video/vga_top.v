`timescale 1ns/1ps
// ---------------------------------------------------------------
// vga_top.v  —  wires the timing generator to the test pattern.
//
//   This is the full video pipeline MINUS the output stage.
//   For VGA: connect red/green/blue/hsync/vsync to output pins
//            (via a resistor DAC for the color bits).
//   For HDMI/DVI on the Tang Nano 9K: feed these same signals into
//            a TMDS encoder + serializer (see Lushay Labs HDMI tutorial).
//            The pixel clock comes from the board's rPLL.
// ---------------------------------------------------------------
module vga_top (
    input  wire       pix_clk,   // ~25 MHz from a PLL on real hardware
    input  wire       rst,
    output wire       hsync,
    output wire       vsync,
    output wire [3:0] red,
    output wire [3:0] green,
    output wire [3:0] blue
);
    wire        visible;
    wire [9:0]  x, y;

    vga_timing timing (
        .pix_clk(pix_clk), .rst(rst),
        .hsync(hsync), .vsync(vsync), .visible(visible),
        .x(x), .y(y)
    );

    test_pattern pattern (
        .visible(visible), .x(x), .y(y),
        .red(red), .green(green), .blue(blue)
    );
endmodule
