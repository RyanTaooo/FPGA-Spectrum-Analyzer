`timescale 1ns/1ps
module vga_timing_tb;
    reg pix_clk, rst;
    wire hsync, vsync, visible;
    wire [9:0] x, y;

    vga_timing dut (
        .pix_clk(pix_clk), .rst(rst),
        .hsync(hsync), .vsync(vsync), .visible(visible),
        .x(x), .y(y)
    );

    always #20 pix_clk = ~pix_clk;   // 25 MHz

    integer visible_pixels, total_pixels;
    integer max_x, max_y;
    reg counting;

    initial begin
        $dumpfile("vga_timing.vcd");
        $dumpvars(0, vga_timing_tb);
        pix_clk = 0; rst = 1;
        visible_pixels = 0; total_pixels = 0;
        max_x = 0; max_y = 0;
        counting = 0;
        #100 rst = 0;
    end

    // Gate counting to exactly one frame: start counting when we first
    // enter the visible region at x=0,y=0; stop when we return to y=0 after
    // having left it. Simplest robust approach: count within a window that
    // starts at the first visible pixel and spans exactly H_TOTAL*V_TOTAL.
    integer pix_since_start;
    reg started;
    initial begin started = 0; pix_since_start = 0; end

    always @(posedge pix_clk) begin
        if (!rst) begin
            if (!started && visible) begin
                started <= 1;           // frame-align to first visible pixel
            end
            if (started && pix_since_start < 800*525) begin
                pix_since_start <= pix_since_start + 1;
                total_pixels <= total_pixels + 1;
                if (visible) begin
                    visible_pixels <= visible_pixels + 1;
                    if (x > max_x) max_x <= x;
                    if (y > max_y) max_y <= y;
                end
            end
        end
    end

    initial begin
        #18000000;   // enough for rst + alignment + one full frame
        $display("visible pixels: %0d  (expected %0d)", visible_pixels, 640*480);
        $display("total pixels:   %0d  (expected %0d)", total_pixels, 800*525);
        $display("max x seen: %0d (expect 639), max y seen: %0d (expect 479)", max_x, max_y);
        if (visible_pixels == 640*480 && max_x == 639 && max_y == 479)
            $display("PASS: exactly 640x480 visible, coords 0..639 x 0..479.");
        else
            $display("FAIL: timing off.");
        $finish;
    end
endmodule
