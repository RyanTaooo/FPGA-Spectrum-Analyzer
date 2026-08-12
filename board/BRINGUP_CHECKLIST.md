# Board Bring-Up Checklist — Tang Nano 9K

Flash things in THIS ORDER. Never jump to the full design first — if it
doesn't work you'll have no idea which of six subsystems is at fault.
Each step confirms one layer so any failure is isolated. Same discipline
as the sim work: verify each stage before adding the next.

## Step 0 — Toolchain + board alive
- [ ] Install Gowin EDA Education (done / in progress).
- [ ] Plug in Tang Nano 9K. On Windows you may need the USB driver
      (Zadig/WinUSB) before the programmer sees it. If "no device",
      that's the driver, not the board.
- [ ] Open Gowin, New Project → device **GW1NR-LV9QN88PC6/I5**.

## Step 1 — LED blink  (proves the WHOLE pipeline)
- [ ] Add `led_blink.v` + `tangnano9k.cst` (use "Add From Template"
      for clk + leds to guarantee correct pins).
- [ ] Synthesize → Place & Route → Program to SRAM (fast, volatile).
- [ ] **LEDs rotate?** Then synth, P&R, USB programmer, and flash all
      work. This is the single most important checkpoint — everything
      later is now debugging YOUR logic, not the setup.
- [ ] Program to FLASH to make it persist across power cycles.

## Step 2 — UART echo  (optional but useful debug channel)
- [ ] Port your verified `uart_tx.v` / `uart_rx.v` to send a byte to
      the PC over the on-board USB-UART. Gives you a text debug channel
      for everything after this. (Lushay "Debugging & UART" tutorial.)

## Step 3 — SPI + ADC  (your breadboard front end)
- [ ] Wire the 4 SPI pins to your MCP3008 (cs_n, sclk, mosi, miso).
- [ ] Flash a small design: `spi_mcp3008.v` reading CH0, display the
      10-bit value on the 6 LEDs (top bits) or print over UART.
- [ ] Whistle/talk at the mic → the value should move. This confirms
      the analog front end you already bench-verified now talks to the
      FPGA. Compare against your SPI datasheet reading.

## Step 4 — Video  (the un-simulatable part)
- [ ] Configure the **rPLL** (Gowin IP wizard): 27MHz → 25.2MHz pixel
      + 5x serial clock.
- [ ] Add the **TMDS** encoder + serializer — copy the Sipeed
      TangNano-9K-example HDMI project or follow Lushay's HDMI tutorial.
- [ ] Feed it your verified `vga_timing.v` + `test_pattern.v` (color
      bars). **Bars on the monitor?** The whole video path works.
      (If HDMI fights you: fall back to 3-resistor VGA — identical
      timing, trivial output stage.)

## Step 5 — Full analyzer
- [ ] Bring in `analyzer_board_top.v`. Resolve the TODO_HW items:
      real rPLL, real TMDS, the double-buffered height CDC, and the
      frame-start controller for the filterbank.
- [ ] Swap `test_pattern` for `spectrum_render`.
- [ ] Whistle → a bar rises at that frequency. That's the analyzer.

## Step 6 — Radar integration (Phase 5)
- [ ] Feed the radar amp output into the ADC instead of the mic.
- [ ] Add the bin→Hz→mph axis (31.4 Hz/mph at X-band).
- [ ] Clock a passing car. Film it. That's the demo.

---
### Notes
- Program to **SRAM** while iterating (fast, wipes on power-off).
  Program to **FLASH** once a stage works (persists).
- Avoid JTAG/MODE0/1/DONE pins unless you know what you're doing.
- BANK3 pins (79-86) are **1.8V** — do not put 3.3V logic there.
- HDMI IO ports are pulled up; be careful reusing them as GPIO.
