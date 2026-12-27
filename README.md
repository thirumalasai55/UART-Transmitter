# UART-Transmitter
Synthesizable UART serial transmitter and baud-rate generator in Verilog for sending bytes from an FPGA/ASIC chip to a PC terminal.
# UART Transmitter & Baud-Rate Generator (8N1)

A synthesizable Verilog HDL UART TX module and baud-rate generator designed for FPGA-to-PC serial communication.

## Frame format (8N1)

Standard 8N1 framing sends **1 start bit**, **8 data bits (LSB first, D0 to D7)**, and **1 stop bit**, returning to the idle high state.

```text
Idle (1)   Start (0)  D0    D1    D2    D3    D4    D5    D6    D7    Stop (1)  Idle (1)
-----------+          +-----+-----+-----+-----+-----+-----+-----+-----+         +---------
           |          |     |     |     |     |     |     |     |     |         |
           +----------+     +-----+-----+-----+-----+-----+-----+-----+---------+
           <--- 1 T --> <-- 1 T per bit (total 10 bit periods per frame) --->

```

* **Idle:** Held at logic `1` when no transfer is active.
* **Start bit:** Single logic `0` transition that gives the receiver a reference edge.
* **Data bits (`D0`–`D7`):** Transmitted least-significant bit first. For example, `8'h55` (`01010101`) puts `D0 = 1` on the wire first.
* **Stop bit:** Logic `1` for at least one bit period to close the frame.

## Baud-rate clock divider calculations (50 MHz)

For a system clock $f_{\text{clk}} = 50\text{ MHz}$ ($50{,}000{,}000\text{ Hz}$) and target baud rate $B$:

$$\text{Divisor} = \frac{f_{\text{clk}}}{B}$$

When generating a 1x `baud_tick` pulse every `DIVISOR` clock cycles, the terminal count (wrap value) of a zero-based counter is `DIVISOR - 1`.

| Baud rate ($B$) | Exact divider ($50{,}000{,}000 / B$) | Nearest integer divisor | Counter max (`DIVISOR - 1`) | Actual baud rate | Relative error |
| --- | --- | --- | --- | --- | --- |
| **9600** | 5208.3333 | 5208 | 5207 | 9600.61 bps | +0.006% |
| **115200** | 434.0278 | 434 | 433 | 115207.37 bps | +0.006% |

### Oversampling note (for RX)

A TX-only block can run directly at 1x `baud_tick`. If you pair it with a receiver using **16x oversampling**, replace $B$ with $16B$:

* **9600 baud (16x):** $50{,}000{,}000 / 153{,}600 = 325.52 \rightarrow 326$ (actual ~153.37 kHz, -0.15%)
* **115200 baud (16x):** $50{,}000{,}000 / 1{,}843{,}200 = 27.13 \rightarrow 27$ (actual ~1.852 MHz, +0.47%)

## Impact of baud-rate mismatch

Asynchronous UART has no shared clock wire, so the receiver relies on the falling edge of the start bit to align internal sampling points across the remaining 9 bits (8 data + 1 stop).

* **Cumulative drift:** A frequency error $\Delta f / f$ shifts the sampling instant by roughly $(N + 0.5) \cdot (\Delta f / f)$ bit periods by bit $N$.
* **Practical tolerance:** With mid-bit sampling, total combined mismatch between TX and RX generally needs to stay within roughly **±2% to ±5%** depending on stop-bit checking and jitter.
* **Failure modes:**
* **Framing errors:** Sampled stop bit reads as `0` instead of `1`, breaking frame resynchronization.
* **Bit slips / corrupted bytes:** Late or early sampling reads adjacent bits (for instance, turning `8'h55` into shifted or wrong ASCII characters on a PC terminal).
* **Burst/line-noise sensitivity:** Small mismatches that pass short test bytes can fail on long streams or when combined with oscillator tolerance and cable capacitance.



## Module port plan

### `baud_gen` (clock divider)

| Port | Direction | Width | Active / Reset | Purpose |
| --- | --- | --- | --- | --- |
| `clk` | input | 1 | Rising edge | 50 MHz FPGA system clock |
| `rst_n` | input | 1 | Active-low async/sync | Resets counter and `baud_tick` |
| `baud_div` | input | 16 | — | Programmable `DIVISOR` (e.g., `5208` or `434`) |
| `baud_tick` | output | 1 | 1-cycle pulse | Bit-rate strobe for `uart_tx` |

### `uart_tx` (8N1 serializer)

| Port | Direction | Width | Active / Reset | Purpose |
| --- | --- | --- | --- | --- |
| `clk` | input | 1 | Rising edge | 50 MHz FPGA system clock |
| `rst_n` | input | 1 | Active-low | Returns FSM to `IDLE` and `tx` to `1` |
| `baud_tick` | input | 1 | 1-cycle pulse | Advances bit shift timing |
| `tx_start` | input | 1 | Pulse | Latches `tx_data` when `tx_busy` is `0` |
| `tx_data` | input | 8 | — | Byte to transmit (LSB shifted out first) |
| `tx` | output | 1 | Idle `1` | Serial output pin to USB-UART bridge |
| `tx_busy` | output | 1 | High while active | Deasserted once stop bit completes |

## Repository layout

- `baud_gen.v` — Parameterized clock divider generating a 1-cycle `tick` strobe
- `baud_gen_tb.v` — Self-checking testbench verifying reset behavior and tick spacing
- `uart_tx.v` — 8N1 serial transmitter (in progress / next)

## Simulation & EDA Playground

- **Live waveform / run:** [EDA Playground — baud_gen](<https://www.edaplayground.com/x/QvaL>)
- **Verified run (`iverilog -Wall -g2012`):** `PASS: observed 2 ticks with exact period 434 cycles` (`baud_gen_tb.vcd`)

```bash
iverilog -g2012 -Wall -o baud_gen_tb.vvp baud_gen.v baud_gen_tb.v
vvp baud_gen_tb.vvp
