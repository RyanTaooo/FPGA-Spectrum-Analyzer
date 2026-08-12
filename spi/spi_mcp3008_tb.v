`timescale 1ns/1ps
module spi_mcp3008_tb;
    localparam CLK_DIV = 4;

    reg        clk, rst, start;
    reg  [2:0] channel;
    wire       cs_n, sclk, mosi;
    reg        miso;
    wire [9:0] adc_data;
    wire       busy, done;

    localparam [9:0] FAKE_RESULT = 10'h2A5;   // 677

    spi_mcp3008 #(.CLK_DIV(CLK_DIV)) dut (
        .clk(clk), .rst(rst), .start(start), .channel(channel),
        .cs_n(cs_n), .sclk(sclk), .mosi(mosi), .miso(miso),
        .adc_data(adc_data), .busy(busy), .done(done)
    );

    always #5 clk = ~clk;

    // ---- fake MCP3008 ----
    // The master samples MISO on SCLK RISING edges. The chip must therefore
    // have each bit stable BEFORE the rising edge, i.e. it updates MISO on
    // FALLING edges. Master sends 5 command bits on rises #0..#4 (chip reads
    // them). The chip outputs the null bit so it's valid at rise #6, then the
    // 10 data bits on rises #7..#16.
    // So on the falling edge that PRECEDES rise N, present the right bit.
    integer fall_cnt;
    reg [10:0] tx_frame;   // {null, B9..B0}
    reg cs_prev;

    initial begin
        miso = 1'b0;
        fall_cnt = 0;
        cs_prev = 1'b1;
        tx_frame = {1'b0, FAKE_RESULT};
    end

    always @(posedge clk) begin
        if (cs_prev == 1'b1 && cs_n == 1'b0) fall_cnt <= 0;
        cs_prev <= cs_n;
    end

    // update MISO on falling edges. The falling edge index maps to the
    // NEXT rising edge the master will sample.
    always @(negedge sclk) begin
        if (!cs_n) begin
            // after this falling edge comes rising edge (fall_cnt+1).
            // command occupies rises 0..4; null bit sampled at rise 5+? 
            // We want data window rises 6..16 (11 bits: null + 10).
            // present tx_frame[10 - (nextRise - 6)] for nextRise in 6..16
            if ((fall_cnt+1) >= 6 && (fall_cnt+1) <= 16)
                miso <= tx_frame[10 - ((fall_cnt+1) - 6)];
            else
                miso <= 1'b0;
            fall_cnt <= fall_cnt + 1;
        end
    end

    initial begin
        $dumpfile("spi_mcp3008.vcd");
        $dumpvars(0, spi_mcp3008_tb);
        clk = 0; rst = 1; start = 0; channel = 3'd0;
        #20 rst = 0;
        #20;
        start = 1; #10 start = 0;

        wait (done == 1'b1);
        $display("done: adc_data = 0x%03h (%0d), expected 0x%03h (%0d)",
                 adc_data, adc_data, FAKE_RESULT, FAKE_RESULT);
        if (adc_data === FAKE_RESULT) $display("PASS: ADC result matches.");
        else                          $display("FAIL: mismatch.");
        #100 $finish;
    end

    initial begin
        #50000;
        $display("TIMEOUT: done never fired");
        $finish;
    end
endmodule
