`timescale 1ns/1ps
module uart_rx_tb;
    localparam CLKS_PER_BIT = 10;
    localparam BIT_PERIOD   = CLKS_PER_BIT * 10;

    reg        clk;
    reg        rst;
    reg        rx;
    wire [7:0] rx_data;
    wire       rx_done;

    // latched copy so we don't miss the one-cycle rx_done pulse
    reg        got_byte;
    reg  [7:0] got_data;

    uart_rx #(.CLKS_PER_BIT(CLKS_PER_BIT)) dut (
        .clk(clk), .rst(rst), .rx(rx),
        .rx_data(rx_data), .rx_done(rx_done)
    );

    always #5 clk = ~clk;

    // capture the pulse the instant it happens, from a parallel process
    always @(posedge clk) begin
        if (rx_done) begin
            got_byte <= 1'b1;
            got_data <= rx_data;
        end
    end

    task send_byte(input [7:0] b);
        integer i;
        begin
            rx = 1'b0; #(BIT_PERIOD);
            for (i = 0; i < 8; i = i + 1) begin
                rx = b[i]; #(BIT_PERIOD);
            end
            rx = 1'b1; #(BIT_PERIOD);
        end
    endtask

    initial begin
        $dumpfile("uart_rx.vcd");
        $dumpvars(0, uart_rx_tb);
        clk = 0; rst = 1; rx = 1'b1; got_byte = 0; got_data = 0;
        #20 rst = 0;
        #20;
        send_byte(8'hA5);
        wait (got_byte == 1'b1);
        $display("rx_done captured, rx_data = 0x%02h (expected A5)", got_data);
        if (got_data === 8'hA5) $display("PASS: received byte matches.");
        else                    $display("FAIL: got 0x%02h, expected 0xA5", got_data);
        #100;
        $finish;
    end

    initial begin
        #50000;
        $display("TIMEOUT: rx_done never fired");
        $finish;
    end
endmodule
