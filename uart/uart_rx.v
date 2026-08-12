`timescale 1ns/1ps
module uart_rx #(
    parameter CLKS_PER_BIT = 10
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       rx,
    output reg  [7:0] rx_data,
    output reg        rx_done
);
    localparam IDLE  = 2'd0;
    localparam START = 2'd1;
    localparam DATA  = 2'd2;
    localparam STOP  = 2'd3;

    reg [1:0] state;
    reg [$clog2(CLKS_PER_BIT)-1:0] clk_count;
    reg [2:0] bit_index;

    always @(posedge clk) begin
        if (rst) begin
            state     <= IDLE;
            rx_done   <= 1'b0;
            rx_data   <= 8'd0;
            clk_count <= 0;
            bit_index <= 0;
        end else begin
            rx_done <= 1'b0;
            case (state)
            IDLE: begin
                clk_count <= 0;
                bit_index <= 0;
                if (rx == 1'b0) state <= START;
            end
            START: begin
                if (clk_count < (CLKS_PER_BIT-1)/2) begin
                    clk_count <= clk_count + 1'b1;
                end else begin
                    if (rx == 1'b0) begin
                        clk_count <= 0;
                        state     <= DATA;
                    end else begin
                        state <= IDLE;
                    end
                end
            end
            DATA: begin
                if (clk_count < CLKS_PER_BIT-1) begin
                    clk_count <= clk_count + 1'b1;
                end else begin
                    clk_count          <= 0;
                    rx_data[bit_index] <= rx;
                    if (bit_index < 7) begin
                        bit_index <= bit_index + 1'b1;
                    end else begin
                        bit_index <= 0;
                        state     <= STOP;
                    end
                end
            end
            STOP: begin
                rx_done <= 1'b1;
                state   <= IDLE;
            end
            default: state <= IDLE;
            endcase
        end
    end
endmodule
