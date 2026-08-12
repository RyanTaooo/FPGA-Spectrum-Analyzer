`timescale 1ns/1ps
// ---------------------------------------------------------------
// led_blink.v  —  BOARD-DAY "HELLO WORLD"
//
//   Flash this FIRST, before anything else. Its only purpose is to
//   prove the full pipeline works: Gowin synthesis -> place & route
//   -> USB programmer -> flash -> board actually runs your logic.
//   If the LEDs blink, your toolchain and board are good and every
//   later step is debugging YOUR design, not the setup.
//
//   Tang Nano 9K: 27 MHz clock, 6 on-board LEDs (ACTIVE LOW),
//   S1 button as reset.
// ---------------------------------------------------------------
module led_blink (
    input  wire       clk,       // 27 MHz on-board oscillator
    input  wire       rst_n,     // S1 button, active LOW
    output reg  [5:0]  led        // 6 on-board LEDs, active LOW
);
    // 27,000,000 cycles = 1 second. Count to ~13.5M for a 0.5s toggle.
    localparam HALF_SEC = 24'd13_500_000;
    reg [23:0] counter;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            counter <= 0;
            led     <= 6'b111110;   // active low: one LED on
        end else if (counter == HALF_SEC) begin
            counter <= 0;
            led     <= {led[4:0], led[5]};   // rotate the lit LED
        end else begin
            counter <= counter + 1'b1;
        end
    end
endmodule
