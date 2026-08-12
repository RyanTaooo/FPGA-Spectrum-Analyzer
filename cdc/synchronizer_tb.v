`timescale 1ns/1ps
module synchronizer_tb;
    reg dest_clk, rst, async_in;
    wire sync_out;

    synchronizer dut(.dest_clk(dest_clk), .rst(rst), .async_in(async_in), .sync_out(sync_out));

    always #5 dest_clk = ~dest_clk;   // destination domain clock

    initial begin
        $dumpfile("synchronizer.vcd");
        $dumpvars(0, synchronizer_tb);
        dest_clk = 0; rst = 1; async_in = 0;
        #12 rst = 0;

        // toggle async_in at times NOT aligned to dest_clk (simulating a
        // signal from another domain arriving whenever it wants)
        #7  async_in = 1;
        #13 async_in = 0;
        #9  async_in = 1;
        #100;

        // check: sync_out should track async_in but delayed by 2 clocks,
        // and never glitch. Final value of async_in is 1, so sync_out
        // should settle to 1.
        if (sync_out === 1'b1) $display("PASS: synchronized output tracked input (settled to 1).");
        else $display("FAIL: sync_out=%b, expected 1", sync_out);
        $finish;
    end
endmodule
