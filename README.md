# Real-Time FPGA Spectrum Analyzer

A real-time spectrum analyzer implemented in Verilog on a **Sipeed Tang Nano 9K (Gowin GW1NR-9)**. External ADC samples an analog signal, the FPGA computes its frequency content, and a live spectrum will render to HDMI — all as parallel digital logic, with no processor in the signal path.

**Endgame:** feed the [X-band Doppler radar gun](https://github.com/RyanTaooo/doppler-radar-speed-gun)'s amplifier output into this board. Final system = `analog RF front end → ADC → FPGA DSP → HDMI display` — the literal architecture of a production radar processor, at hobby scale.

> **Status:** Simulation-verified plumbing complete (UART, SPI, CDC, video timing). DSP and hardware bring-up in progress.

---

## Module status

| Module | Purpose | Sim verified | On hardware |
|---|---|---|---|
| `uart_tx.v` | 8N1 UART transmitter | ✅ | ⏳ |
| `uart_rx.v` | 8N1 UART receiver | ✅ | ⏳ |
| `spi_mcp3008.v` | SPI master for MCP3008 ADC | ✅ | ⏳ |
| `synchronizer.v` | 2-flop metastability synchronizer | ✅ | ⏳ |
| `async_fifo.v` | Gray-code dual-clock FIFO | ✅ | ⏳ |
| `vga_timing.v` | 640×480 @ 60 Hz timing generator | ✅ | ⏳ |
| `test_pattern.v` | 8-bar color test pattern | ✅ | ⏳ |
| `goertzel_bin.v` | Fixed-point Goertzel filterbank | 🔨 in progress | — |
| `fft_pipelined.v` | 256-pt radix-2 FFT | ⏳ planned | — |
| `tmds_serializer.v` | HDMI/DVI output stage | ⏳ planned (hardware only) | — |

Every module has a **self-checking Icarus Verilog testbench** and, where applicable, a **Python / NumPy fixed-point golden model** the RTL is verified against.

---

## Architecture

```text
Analog front end                        ~20 kHz sample domain
┌───────────────┐   ┌────┐   ┌───────────────────┐
│ MAX4466 mic   │──▶│ RC │──▶│ MCP3008 SPI ADC   │
│ (or radar amp)│   └────┘   └───────────────────┘
└───────────────┘                     │
                                      ▼
                          ┌───────────────────┐
                          │ SPI master FSM    │
                          └───────────────────┘
                                      │
                                      ▼  gray-code pointers
                          ┌───────────────────────┐
                          │ Async FIFO (BRAM)     │  dual-clock crossing
                          │ sample clk → pixel clk│
                          └───────────────────────┘
                                      │
                                      ▼  25 MHz pixel domain
                          ┌───────────────────┐
                          │ Goertzel filter   │
                          │ bank (16 bins,    │
                          │ fixed-point Q)    │
                          └───────────────────┘
                                      │
                                      ▼
┌───────────────────┐     ┌───────────────────┐     ┌───────────┐
│ VGA timing gen    │────▶│ Spectrum renderer │────▶│ HDMI      │
│ (hsync / vsync)   │     │ (RGB)             │     │ (TMDS)    │
└───────────────────┘     └───────────────────┘     └───────────┘
```

Two clock domains, sampling (~20 kHz) and pixel (25 MHz), bridged by a gray-code async FIFO. This is the single most important structural decision in the project; the entire "why can't you just wire it across" story is answered by that FIFO.

## Devlog

### Phase 1 — Verilog fundamentals + UART (from zero)

Went from no Verilog to a working clocked FSM. Core mental model locked in: combinational (`always @(*)`, blocking `=`) vs. sequential (`always @(posedge clk)`, non-blocking `<=`) describe physically different circuits.

**`uart_tx.v`** — 8N1, LSB-first, line idles high. FSM: `IDLE → START → DATA → STOP`, each state holding one bit period via a clock counter. Verified in GTKWave: `tx` line spells 0xA5 = 1,0,1,0,0,1,0,1 (LSB-first) between start and stop bits, each held `CLKS_PER_BIT` cycles.

**`uart_rx.v`** — The harder half — the receiver doesn't own the timing. Detects the start bit (high→low), waits **half a bit period** to center itself, then samples every **full period** to land mid-bit (the trick that makes UART tolerant of clock mismatch). Self-checking TB drives 0xA5 and confirms decode. PASS.

> **Debug story.** Receiver decoded 0xA5 correctly but the testbench hung forever. Traced with `$monitor` on internal state — `rx_done` pulsed for exactly one clock cycle at t=895 ns, but the TB's `send_byte` task was still holding the stop bit, so the `wait(rx_done)` statement wasn't reached until the pulse had already gone low. Fix: a parallel `always @(posedge clk)` block that latches the one-cycle pulse the instant it fires. Lesson: distinguishing a DUT bug from a testbench bug.

### Phase 2 — Video timing

**`vga_timing.v`** — 640×480 @ 60 Hz. Two counters (`h_count` 0–799 sweeps each line, `v_count` 0–524 advances per line) are "where the beam is." Sync pulses (active-low), a `visible` flag, and (x,y) coordinates all derive from comparing counters against standard porch/sync constants. Verified: exactly **307,200 visible pixels** (640×480), **420,000 total** (800×525), coords sweep 0–639 × 0–479.

**`test_pattern.v`** — 8-bar color pattern from (x,y). The swappable "picture" module — later replaced by the oscilloscope trace / spectrum bars while the timing stays fixed. Enforces black during blanking (non-black there confuses the monitor).

> **Debug story.** Color bars first came out doubled/shifted — used `x[9:7]` (which chops the 1024-value range) instead of dividing the 640 visible pixels into 80 px bars. Symptom pointed straight at bad boundary math.

**Hardware TODO:** output stage only. HDMI on Tang Nano is DVI-over-HDMI — same pixel timing, plus a TMDS serializer + rPLL for the pixel clock. Timing module feeds it unchanged. TMDS can't be simulated → hardware bring-up task.

### Phase 3 — Real-world I/O

**`spi_mcp3008.v`** — FSM master driving a 10-bit SPI ADC. Generates SCLK via clock divider; sends the 5-bit command word (start, single-ended mode, 3-bit channel select) MSB-first on MOSI; shifts in the null bit + 10 data bits on MISO. Two-edge discipline: **MOSI driven on SCLK falling edges, MISO sampled on rising edges** (data stable when read). Verified against a simulated MCP3008 across 5 values including 0x000 and 0x3FF.

> **Debug story.** First result was 0x14A — exactly `0x2A5 >> 1`, i.e. shifted one bit. Recognized the "off by one bit" signature → traced to a one-edge misalignment between when the chip presents each bit and when the master samples. Fixed the sampling phase.

### Phase 3 (core) — Clock domain crossing

The concept the whole project is built around. ADC samples in one clock domain (~20 kHz), the display runs in another (25 MHz pixel clock). Wiring data across raw risks **metastability** — a flip-flop sampling a signal mid-change gets stuck between 0 and 1, corrupting data randomly.

**`synchronizer.v`** — Two flip-flops in series in the destination domain. If the first goes metastable it settles before the second samples it → clean output, one cycle late. For single-bit signals.

**`async_fifo.v`** — The real bridge for multi-bit data. Shared memory, separate read/write pointers. Key idea: each side must see the other's pointer to compute full/empty, and a raw multi-bit pointer crossing could be caught mid-change. Fix = **gray code** (only one bit changes at a time), so a mid-transition read is at worst off by that one bit — then synchronized through the 2-flop synchronizer. Verified: 40 values crossed between two different clocks in order, uncorrupted.

> **Debug story.** The FIFO passed first try, but three testbenches failed before the checker was right — all from the FIFO's one-cycle read latency (assert `rd_en`, data appears the *next* cycle). Nailed it only after a cycle-by-cycle probe printing `rd_en` and `rd_data` side by side to *see* the gap. Lesson: when a synchronous memory seems "off by one," it's usually read-latency in how you're checking it, not a bug in the thing.

### Bench-verified analog front end

Confirmed the MCP3008 + MAX4466 front end without the FPGA in the loop: 3.3 V rail steady, VDD/VREF referenced, mic output biased mid-rail (~1.65 V), signal present at ADC CH0 (meter wobble on sound). SPI pins left for FPGA bring-up.

[FPGA lights video](https://drive.google.com/file/d/16gKibeyRw4677Jg2JwCqxM0-J1kDsJ0H/view?usp=sharing)

---

## What's next

- **DSP.** Stage 1 = 16-band Goertzel filterbank (fixed-point, MAC arithmetic — the honest complete spectrum analyzer). Stage 2 = pipelined 256-point radix-2 FFT (butterfly unit, twiddle ROM, bit-reversed addressing, alpha-max + beta-min magnitude approximation). Both verified against NumPy on identical input vectors.
- **Hardware bring-up** when the Tang Nano output stage is wired: TMDS serializer + rPLL for the pixel clock, then physical HDMI output.
- **Radar integration.** Feed the [Doppler radar](https://github.com/RyanTaooo/doppler-radar-speed-gun)'s amplifier output into the ADC (already biased near mid-rail). Calibrated axis: bin → Hz → mph at 31.4 Hz/mph.

---

## Concepts this project exercises

- Combinational vs. sequential logic and how Verilog infers flip-flops
- Clock domain crossing: metastability, 2-flop synchronizers, gray-code dual-clock FIFOs
- Hard real-time: why a display needs a pixel every ~40 ns with zero exceptions, and why that's trivial in hardware and impossible to guarantee in software
- Pipelining: continuous-stream FFT processing, latency vs. throughput
- Fixed-point arithmetic: Q-format, scaling, overflow, bit-width choice
- Self-checking testbench design and DUT vs. TB bug isolation

---

## Toolchain

Gowin EDA (synthesis, P&R, bitstream) · Icarus Verilog (simulation) · GTKWave (waveform viewer) · Python + NumPy (fixed-point golden models)

---

*Ryan Tao · [ryanlintao.com](https://ryanlintao.com)*
