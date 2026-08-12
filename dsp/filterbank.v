`timescale 1ns/1ps
// ---------------------------------------------------------------
// filterbank.v  —  16-bin Goertzel filterbank (time-shared)
//   One datapath reused across 16 coefficients. Fixed timing:
//   process all N samples into s1/s2, THEN (in a separate MAG step)
//   compute mag2 from the settled states, THEN advance to next bin.
// ---------------------------------------------------------------
module filterbank #(
    parameter FRAC    = 12,
    parameter N       = 32,
    parameter NBINS   = 16,
    parameter DATA_W  = 16,
    parameter COEFF_W = 16,
    parameter STATE_W = 32,
    parameter MAG_W   = 64
)(
    input  wire                     clk,
    input  wire                     rst,
    input  wire                     start,
    input  wire                     sample_valid,
    input  wire signed [DATA_W-1:0] sample,
    output reg                      done
);
    reg signed [COEFF_W-1:0] coeff_mem  [0:NBINS-1];
    reg signed [DATA_W-1:0]  sample_mem [0:N-1];
    reg signed [MAG_W-1:0]   mag2       [0:NBINS-1];

    initial $readmemh("coeffs.hex", coeff_mem);

    localparam S_IDLE=3'd0, S_LOAD=3'd1, S_RUN=3'd2, S_MAG=3'd3, S_NEXT=3'd4, S_DONE=3'd5;
    reg [2:0] state;

    reg [$clog2(N+1)-1:0]   load_cnt;
    reg [$clog2(NBINS)-1:0] bin_idx;
    reg [$clog2(N+1)-1:0]   samp_idx;

    reg signed [STATE_W-1:0] s1, s2;
    reg signed [COEFF_W-1:0] cur_coeff;

    wire signed [DATA_W-1:0]  cur_sample = sample_mem[samp_idx];
    wire signed [COEFF_W+STATE_W-1:0] coeff_s1 = cur_coeff * s1;
    wire signed [STATE_W-1:0] coeff_s1_sc = coeff_s1 >>> FRAC;
    wire signed [STATE_W-1:0] s0 = cur_sample + coeff_s1_sc - s2;

    wire signed [2*STATE_W-1:0] s1sq = s1 * s1;
    wire signed [2*STATE_W-1:0] s2sq = s2 * s2;
    wire signed [COEFF_W+STATE_W-1:0] c_s1 = cur_coeff * s1;
    wire signed [STATE_W-1:0] c_s1_sc = c_s1 >>> FRAC;
    wire signed [2*STATE_W-1:0] cross = c_s1_sc * s2;

    integer j;
    always @(posedge clk) begin
        if (rst) begin
            state <= S_IDLE; done <= 0; load_cnt <= 0;
            bin_idx <= 0; samp_idx <= 0; s1 <= 0; s2 <= 0;
            for (j=0; j<NBINS; j=j+1) mag2[j] <= {MAG_W{1'b0}};
        end else begin
            done <= 0;
            case (state)
            S_IDLE:
                if (start) begin load_cnt <= 0; state <= S_LOAD; end

            S_LOAD:
                if (sample_valid) begin
                    sample_mem[load_cnt] <= sample;
                    if (load_cnt == N-1) begin
                        bin_idx <= 0; cur_coeff <= coeff_mem[0];
                        s1 <= 0; s2 <= 0; samp_idx <= 0;
                        state <= S_RUN;
                    end else
                        load_cnt <= load_cnt + 1'b1;
                end

            // process all N samples for the current bin
            S_RUN: begin
                s1 <= s0;
                s2 <= s1;
                if (samp_idx == N-1)
                    state <= S_MAG;      // all N absorbed; states now settled
                else
                    samp_idx <= samp_idx + 1'b1;
            end

            // compute magnitude from the settled states
            S_MAG: begin
                mag2[bin_idx] <= s1sq + s2sq - cross;
                state <= S_NEXT;
            end

            // advance to next bin or finish
            S_NEXT: begin
                if (bin_idx == NBINS-1)
                    state <= S_DONE;
                else begin
                    bin_idx   <= bin_idx + 1'b1;
                    cur_coeff <= coeff_mem[bin_idx + 1];
                    s1 <= 0; s2 <= 0; samp_idx <= 0;
                    state <= S_RUN;
                end
            end

            S_DONE: begin
                done <= 1'b1;
                state <= S_IDLE;
            end
            endcase
        end
    end
endmodule
