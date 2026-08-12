`timescale 1ns/1ps
// ---------------------------------------------------------------
// vga_timing.v  —  640x480 @ 60Hz video timing generator
//
//   Output-agnostic: produces the standard sync + coordinate stream.
//   Feed hsync/vsync/RGB straight to a VGA resistor DAC, OR feed the
//   same signals into a TMDS serializer for HDMI/DVI. The timing here
//   is identical either way.
//
//   Standard 640x480@60 numbers (pixel clock = 25.175 MHz, we use 25):
//     Horizontal:  visible 640, front porch 16, sync 96, back porch 48
//                  -> total 800 pixels per line
//     Vertical:    visible 480, front porch 10, sync  2, back porch 33
//                  -> total 525 lines per frame
//     Both syncs are ACTIVE LOW for this mode.
// ---------------------------------------------------------------
module vga_timing (
    input  wire       pix_clk,     // ~25 MHz pixel clock
    input  wire       rst,
    output reg        hsync,
    output reg        vsync,
    output reg        visible,     // high when inside the 640x480 area
    output reg [9:0]  x,           // pixel column 0..639 (only valid when visible)
    output reg [9:0]  y            // pixel row    0..479 (only valid when visible)
);
    // ---- horizontal timing constants ----
    localparam H_VISIBLE = 640;
    localparam H_FRONT   = 16;
    localparam H_SYNC    = 96;
    localparam H_BACK    = 48;
    localparam H_TOTAL   = H_VISIBLE + H_FRONT + H_SYNC + H_BACK; // 800

    // ---- vertical timing constants ----
    localparam V_VISIBLE = 480;
    localparam V_FRONT   = 10;
    localparam V_SYNC    = 2;
    localparam V_BACK    = 33;
    localparam V_TOTAL   = V_VISIBLE + V_FRONT + V_SYNC + V_BACK; // 525

    reg [9:0] h_count;   // 0..799
    reg [9:0] v_count;   // 0..524

    // ---- counters: h sweeps each line, v advances when a line completes ----
    always @(posedge pix_clk) begin
        if (rst) begin
            h_count <= 0;
            v_count <= 0;
        end else begin
            if (h_count == H_TOTAL-1) begin
                h_count <= 0;
                if (v_count == V_TOTAL-1)
                    v_count <= 0;
                else
                    v_count <= v_count + 1'b1;
            end else begin
                h_count <= h_count + 1'b1;
            end
        end
    end

    // ---- derive sync, visible flag, and pixel coordinates ----
    always @(posedge pix_clk) begin
        // sync pulses fire during the sync portion of each total period.
        // active LOW: low during the sync window, high otherwise.
        hsync <= ~((h_count >= H_VISIBLE + H_FRONT) &&
                   (h_count <  H_VISIBLE + H_FRONT + H_SYNC));
        vsync <= ~((v_count >= V_VISIBLE + V_FRONT) &&
                   (v_count <  V_VISIBLE + V_FRONT + V_SYNC));

        // visible when both counters are inside their visible region
        visible <= (h_count < H_VISIBLE) && (v_count < V_VISIBLE);

        // coordinates (only meaningful while visible)
        x <= (h_count < H_VISIBLE) ? h_count : 10'd0;
        y <= (v_count < V_VISIBLE) ? v_count : 10'd0;
    end
endmodule
