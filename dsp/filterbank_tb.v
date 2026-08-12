`timescale 1ns/1ps
module filterbank_tb;
    localparam FRAC=12, N=32, NBINS=16, MAG_W=64;
    reg clk, rst, start, sample_valid;
    reg signed [15:0] sample;
    wire done;

    filterbank #(.FRAC(FRAC),.N(N),.NBINS(NBINS)) dut (
        .clk(clk),.rst(rst),.start(start),
        .sample_valid(sample_valid),.sample(sample),.done(done)
    );

    always #5 clk=~clk;

    reg signed [15:0] samples [0:N-1];
    reg signed [63:0] expected [0:NBINS-1];
    integer i, errors;

    initial begin
        $dumpfile("filterbank.vcd");
        $dumpvars(0, filterbank_tb);
        $readmemh("fb_samples.hex", samples);
        // read expected decimals
        $readmemh("fb_expected_hex.hex", expected);
        clk=0; rst=1; start=0; sample_valid=0; errors=0;
        #20 rst=0; #10;

        @(posedge clk) start<=1;
        @(posedge clk) start<=0;

        // stream N samples for LOAD
        for (i=0;i<N;i=i+1) begin
            sample<=samples[i]; sample_valid<=1;
            @(posedge clk);
        end
        sample_valid<=0;

        wait(done==1'b1);
        @(posedge clk);
        for (i=0;i<NBINS;i=i+1) begin
            if (dut.mag2[i] !== expected[i]) begin
                $display("bin%0d: got %0d expected %0d  DIFF", i, dut.mag2[i], expected[i]);
                errors=errors+1;
            end else begin
                $display("bin%0d: %0d  ok", i, dut.mag2[i]);
            end
        end
        if (errors==0) $display("PASS: all 16 bins bit-exact with Python filterbank.");
        else $display("FAIL: %0d bins off.", errors);
        #50 $finish;
    end
    initial begin #50000; $display("TIMEOUT"); $finish; end
endmodule
