`timescale 1ns/1ps
// ---------------------------------------------------------------
// uart_tx_tb.v  —  testbench for uart_tx
//   Sends one byte (0xA5) and waits for tx_done.
//   Read the tx line in GTKWave to confirm the bit pattern.
// ---------------------------------------------------------------
module uart_tx_tb;

    localparam CLKS_PER_BIT = 10;

    reg        clk;
    reg        rst;
    reg        tx_start;
    reg  [7:0] tx_data;
    wire       tx;
    wire       tx_busy;
    wire       tx_done;

    // instantiate the DUT, passing the parameter in by name
    uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) dut (
        .clk(clk),
        .rst(rst),
        .tx_start(tx_start),
        .tx_data(tx_data),
        .tx(tx),
        .tx_busy(tx_busy),
        .tx_done(tx_done)
    );

    // clock: 10 ns period (toggle every 5 ns)
    always #5 clk = ~clk;

    initial begin
        $dumpfile("uart_tx.vcd");
        $dumpvars(0, uart_tx_tb);

        // initial values
        clk      = 0;
        rst      = 1;
        tx_start = 0;
        tx_data  = 8'h00;

        // hold reset a few cycles, then release
        #20 rst = 0;

        // kick off a transmission of 0xA5 (= 1010_0101)
        #10;
        tx_data  = 8'hA5;
        tx_start = 1'b1;
        #10 tx_start = 1'b0;    // start is a one-cycle pulse

        // wait until the frame completes
        @(posedge tx_done);
        $display("tx_done seen at t=%0t ns", $time);

        #100;
        $finish;
    end
endmodule
