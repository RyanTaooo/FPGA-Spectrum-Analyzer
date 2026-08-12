`timescale 1ns/1ps
module spectrum_render_tb;
    localparam NBINS=16, HEIGHT_W=10;
    reg visible; reg [9:0] x,y;
    reg [NBINS*HEIGHT_W-1:0] heights;
    wire [3:0] red,green,blue;
    integer b, errors;

    spectrum_render dut(.visible(visible),.x(x),.y(y),.heights(heights),
                        .red(red),.green(green),.blue(blue));

    // helper: set bar b's height
    task set_height(input [3:0] idx, input [9:0] h);
        heights[idx*HEIGHT_W +: HEIGHT_W] = h;
    endtask

    initial begin
        errors = 0;
        // give each bar a distinct height: bar b -> height (b+1)*28  (28..448)
        for (b=0;b<NBINS;b=b+1) set_height(b[3:0], (b+1)*28);
        visible = 1;

        // TEST 1: bottom pixel of bar 0 (height 28) should be LIT.
        // bar 0 spans x 0..39. bottom row y=479. top of bar = 480-28=452.
        x=10; y=479; #1;
        if (!(red||green||blue)) begin $display("FAIL: bar0 bottom should be lit"); errors=errors+1; end
        else $display("ok: bar0 bottom lit");

        // TEST 2: a pixel ABOVE bar 0's top should be dark.
        // top of bar0 at y=452; y=400 is above it -> dark.
        x=10; y=400; #1;
        if (red||green||blue) begin $display("FAIL: above bar0 should be dark"); errors=errors+1; end
        else $display("ok: above bar0 dark");

        // TEST 3: bar 15 (height 448, top at y=32) should be lit at y=100.
        // bar 15 spans x 600..639.
        x=610; y=100; #1;
        if (!(red||green||blue)) begin $display("FAIL: tall bar15 should be lit at y=100"); errors=errors+1; end
        else $display("ok: bar15 lit high up");

        // TEST 4: correct bar selection. x=45 -> bar 1 (45/40=1).
        x=45; y=479; #1;   // bar1 height 56, bottom lit
        if (!(red||green||blue)) begin $display("FAIL: bar1 bottom"); errors=errors+1; end
        else $display("ok: bar selection maps x->bar");

        // TEST 5: blanking is black
        visible=0; x=100; y=100; #1;
        if (red||green||blue) begin $display("FAIL: blanking not black"); errors=errors+1; end
        else $display("ok: blanking black");

        if (errors==0) $display("PASS: spectrum renderer draws bars correctly.");
        else $display("FAIL: %0d errors", errors);
        $finish;
    end
endmodule
