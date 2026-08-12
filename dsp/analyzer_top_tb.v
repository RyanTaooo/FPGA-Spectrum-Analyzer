`timescale 1ns/1ps
module analyzer_top_tb;
    reg clk, rst, start, sample_valid;
    reg signed [15:0] sample;
    wire done;
    reg visible; reg [9:0] x,y;
    wire [3:0] red,green,blue;

    analyzer_top dut(
        .clk(clk),.rst(rst),.start(start),
        .sample_valid(sample_valid),.sample(sample),.done(done),
        .visible(visible),.x(x),.y(y),.red(red),.green(green),.blue(blue));

    always #5 clk=~clk;
    reg signed [15:0] samples[0:31];
    integer i, lit_cols[0:15], b;

    initial begin
        $dumpfile("analyzer.vcd");
        $dumpvars(0, analyzer_top_tb);
        $readmemh("fb_samples.hex", samples);
        clk=0; rst=1; start=0; sample_valid=0; visible=0;
        #20 rst=0; #10;

        // run the filterbank on the two-tone input
        @(posedge clk) start<=1;
        @(posedge clk) start<=0;
        for (i=0;i<32;i=i+1) begin
            sample<=samples[i]; sample_valid<=1; @(posedge clk);
        end
        sample_valid<=0;
        wait(done==1'b1);
        @(posedge clk);

        // now scan the bottom row of the screen (y=479) across all 16 bars
        // and record which bars are lit -> should be bars 3 and 9 (the tones)
        visible=1; y=479;
        for (b=0;b<16;b=b+1) begin
            x = b*40 + 5;    // middle-ish of bar b
            #1;
            lit_cols[b] = (red||green||blue) ? 1 : 0;
            $display("bar %2d: %s", b, lit_cols[b] ? "LIT" : "dark");
        end

        // bars 3 and 9 must be lit; check a clearly-quiet bar is dark
        if (lit_cols[3] && lit_cols[9] && !lit_cols[5] && !lit_cols[15])
            $display("PASS: spectrum shows peaks at bins 3 and 9, quiet bins dark.");
        else
            $display("FAIL: peak pattern wrong.");
        $finish;
    end
    initial begin #50000; $display("TIMEOUT"); $finish; end
endmodule
