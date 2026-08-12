`timescale 1ns/1ps
module async_fifo_tb;
    localparam WIDTH = 10;
    localparam DEPTH = 16;

    reg               wr_clk, wr_rst, wr_en;
    reg  [WIDTH-1:0]  wr_data;
    wire              full;
    reg               rd_clk, rd_rst, rd_en;
    wire [WIDTH-1:0]  rd_data;
    wire              empty;

    async_fifo #(.WIDTH(WIDTH), .DEPTH(DEPTH)) dut (
        .wr_clk(wr_clk), .wr_rst(wr_rst), .wr_en(wr_en), .wr_data(wr_data), .full(full),
        .rd_clk(rd_clk), .rd_rst(rd_rst), .rd_en(rd_en), .rd_data(rd_data), .empty(empty)
    );

    always #17 wr_clk = ~wr_clk;   // slow writer  (~ADC domain)
    always #5  rd_clk = ~rd_clk;   // fast reader  (~display domain)

    integer wi, ri, errors;
    reg [WIDTH-1:0] expected;

    // WRITER: push 100..139 whenever not full
    initial begin
        wr_clk = 0; wr_rst = 1; wr_en = 0; wr_data = 0; wi = 0;
        #40 wr_rst = 0;
        #40;
        while (wi < 40) begin
            @(posedge wr_clk);
            if (!full) begin
                wr_data <= 100 + wi;
                wr_en   <= 1'b1;
                wi = wi + 1;
            end else begin
                wr_en <= 1'b0;
            end
        end
        @(posedge wr_clk); wr_en <= 1'b0;
    end

    // READER: assert rd_en for one cycle, then rd_data is valid on the
    // NEXT rising edge (one-cycle read latency, confirmed by probe).
    initial begin
        $dumpfile("async_fifo.vcd");
        $dumpvars(0, async_fifo_tb);
        rd_clk = 0; rd_rst = 1; rd_en = 0;
        errors = 0; expected = 100; ri = 0;
        #40 rd_rst = 0;
        #250;

        while (ri < 40) begin
            @(posedge rd_clk);
            if (!empty) begin
                rd_en <= 1'b1;
                @(posedge rd_clk);   // this edge registers the read request
                rd_en <= 1'b0;
                @(posedge rd_clk);   // rd_data valid at THIS edge
                if (rd_data !== expected) begin
                    $display("MISMATCH #%0d: got %0d, expected %0d", ri, rd_data, expected);
                    errors = errors + 1;
                end else begin
                    $display("ok #%0d: %0d", ri, rd_data);
                end
                expected = expected + 1;
                ri = ri + 1;
            end
        end

        if (errors == 0) $display("PASS: all 40 values crossed clock domains in order, uncorrupted.");
        else             $display("FAIL: %0d mismatches.", errors);
        $finish;
    end

    initial begin
        #200000; $display("TIMEOUT"); $finish;
    end
endmodule
