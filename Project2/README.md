# Project 2 · FPGA-based RISC-V microcontroller

**David Bardalez and Murray Chen** · iceBlinkPico · iCE40UP5K · 12 MHz

We extended our [Project 1 multicycle RV32I processor](../Project1/) with four memory-mapped peripherals. The CPU uses ordinary `lw` and `sw` instructions to read a button, drive GPIO pins, time events, draw on an 8×8 RGB matrix and exchange bytes with a computer.

In the UART echo demo, the CPU reads each incoming byte and sends it back. All five messages in the [final PowerShell test](log/uart_hardware_test.txt) came back exactly as sent at **115,200 baud**.

[Architecture](#architecture) · [Run the simulations](#run-the-simulations) · [FPGA setup](#build-and-program-the-fpga) · [Memory map](#memory-map)

## Hardware demos

| Assembly program | What we observed on the board |
|---|---|
| [`button.s`](programs/button.s) | Holding SW lit the green LED. We measured about 3.3 V on GPIO bit 0 (`_31b`) while pressed and 0 V when released. |
| [`timer_blink.s`](programs/timer_blink.s) | The red LED blinked. The timer was set to toggle it every 3,000,000 clocks (250 ms). |
| [`matrix_demo.s`](programs/matrix_demo.s) | A dot moved across the matrix row by row. SW cycles its color through red, green and blue. |
| [`uart_loopback.s`](programs/uart_loopback.s) | After pressing and releasing SW, the LED turned green with TX connected to RX and red with the jumper removed. |
| [`uart_echo.s`](programs/uart_echo.s) | The FPGA echoed five messages through an Arduino Uno R3 acting as a USB-to-serial bridge. |

## Architecture

[![Multicycle RV32I CPU, instruction memory and shared data bus connecting memory, GPIO, UART, timer and LED matrix](docs/architecture.png)](docs/architecture.png)

[Open the full diagram](docs/architecture.png)

[`top.sv`](rtl/top.sv) handles power-on reset and maps signals to FPGA pins. [`soc.sv`](rtl/soc.sv) connects the [CPU](rtl/core.sv) to memory and the four peripherals. The CPU fetches instructions separately from the shared data bus.

On a store, the address decoder enables writes only at the selected destination. On a load, the control unit pulses `dmem_rden` for one clock. This matters for the UART because reading `UART_RX` consumes the byte. The SoC delays peripheral read data by one cycle to match [`memory.sv`](rtl/memory.sv).

For example, [`uart_echo.s`](programs/uart_echo.s) polls `UART_STATUS` until bit 1 is set, reads `UART_RX`, waits for bit 0 to clear and writes the byte to `UART_TX`. The [UART](rtl/uart.sv) handles the start bit, eight data bits and stop bit in hardware. At 12 MHz, it uses 104 clocks per bit.

## Run the simulations

Use Python 3, GNU Make and Icarus Verilog (`iverilog` and `vvp`) in a POSIX shell. If you installed OSS CAD Suite in your home directory, run `source ~/oss-cad-suite/environment` first. From the repository root, run all eight testbenches with the commands below.

```sh
cd Project2
make test TESTS="tb_timer tb_led_matrix tb_rv32i tb_extra tb_io tb_uart tb_uart_echo tb_uart_loopback"
```

The expected last line is `ALL SIMULATIONS PASSED`. Plain `make test` runs the first five testbenches. The explicit list adds the three UART tests.

| Testbench | Checks |
|---|---|
| [`tb_timer`](sim/tb_timer.sv) | Timer registers, tick spacing and flag clearing |
| [`tb_led_matrix`](sim/tb_led_matrix.sv) | All 64 pixels decoded from the WS2812B output |
| [`tb_rv32i`](sim/tb_rv32i.sv) and [`tb_extra`](sim/tb_extra.sv) | Project 1 instruction, memory and FENCE tests on the integrated CPU |
| [`tb_io`](sim/tb_io.sv) | GPIO, timer, memory, LEDs, matrix writes and one read pulse per GPIO load |
| [`tb_uart`](sim/tb_uart.sv) | Reset, TX, RX, CPU read and receive overrun · [5/5 passed](log/uart_test.log) |
| [`tb_uart_echo`](sim/tb_uart_echo.sv) | CPU echoed `0x41`, `0x00`, `0xA6` and `0xFF` · [4/4 passed](log/uart_echo_test.log) |
| [`tb_uart_loopback`](sim/tb_uart_loopback.sv) | Connected and disconnected TX/RX paths · [2/2 passed](log/uart_loopback_test.log) |

## Build and program the FPGA

Run these commands from `Project2/` with Yosys, nextpnr-ice40, IcePack and dfu-util on your PATH. The build uses our [assembler](tools/assemble.py) to initialize instruction memory. Changing programs requires rebuilding the bitstream. Loading programs over UART remains a stretch goal.

```sh
make PROGRAM=uart_loopback       # Create build/top.bin without flashing
dfu-util -l                      # Check for 1d50:6146, alt 0, iCE40 bitstream
make prog PROGRAM=uart_loopback  # Build and flash the selected program
```

Use the assembly filename without `.s` for `PROGRAM`. The default is `matrix_demo`. The FPGA build log is in `build/nextpnr.log`.

### UART loopback and computer echo

1. **Loopback.** With the serial bridge disconnected, connect FPGA TX (`_20a`) to FPGA RX (`_18a`). Run `uart_loopback` and press SW. The LED turns blue while held. On release, the CPU sends four bytes and checks the replies. Green means all four matched. Red means a timeout, overrun or mismatch.
2. **Computer echo.** Remove the loopback jumper before connecting a bridge. Flash with `make prog PROGRAM=uart_echo`. Connect a **3.3 V logic** USB-to-UART bridge with a common ground, FPGA TX to bridge RX and FPGA RX to bridge TX. Power the boards separately over USB and leave the bridge VCC disconnected.
3. **Check the reply.** Open the bridge's serial port at **115200, 8 data bits, no parity, 1 stop bit** with flow control and local echo disabled. Send `Hello` and check that exactly one copy comes back.

We used an Uno R3 with RESET grounded so its USB interface handled the serial connection. The Uno uses 5 V logic. **Do not drive FPGA RX directly from a 5 V output.** With the Uno's onboard series resistance and our 5 kΩ / 10 kΩ divider, we measured 3.13 V at the FPGA RX input while idle.

### Other board connections

See [`iceBlinkPico.pcf`](iceBlinkPico.pcf) for the FPGA pin assignments.

| Signal | Board connection |
|---|---|
| Button | Onboard SW, active low at the pin and read as 1 when pressed |
| GPIO bits 0 through 7 | `_31b`, `_29b`, `_37a`, `_36b`, `_39a`, `_38b`, `_41a`, `_42b` |
| Matrix data | `_45a` to DIN. `_48b` carries the same signal. |

The matrix demo uses one dim pixel at a time. Check the power supply rating before lighting more pixels at higher brightness.

## Memory map

All peripheral addresses fit in a 12-bit negative offset, so a program can
reach them from `x0` with an instruction like `sw t0, TIMER_CTRL(x0)`.
The names below are defined in `programs/mmio.inc`.

| Address | Name | R/W | Meaning |
|---|---|---|---|
| `0x00000000-0x00000FFF` | | R/W | data memory (4 kB) |
| `0x00001000-0x00001FFF` | | R | instruction memory (4 kB), programs start at `0x1000` |
| `0xFFFFFE00 + 4*i` | `MATRIX` | W | LED matrix pixel i = 8*row + column, color `0x00RRGGBB` |
| `0xFFFFFF00` | `GPIO_OUT` | R/W | bits 7-0 drive the 8 GPIO pins |
| `0xFFFFFF04` | `GPIO_IN` | R | bit 0 = button SW (1 = pressed) |
| `0xFFFFFF10` | `UART_TX` | W | send low byte when TX is idle |
| `0xFFFFFF14` | `UART_RX` | R | received byte (a load removes it) |
| `0xFFFFFF18` | `UART_STATUS` | R | bit 0 TX busy, bit 1 RX ready, bit 2 RX overrun (latched until reset) |
| `0xFFFFFF20` | `TIMER_CTRL` | R/W | bit 0 = enable |
| `0xFFFFFF24` | `TIMER_PERIOD` | R/W | clocks between ticks |
| `0xFFFFFF28` | `TIMER_COUNT` | R | current count |
| `0xFFFFFF2C` | `TIMER_FLAG` | R/W | Set on a tick. Write any value to clear. |
| `0xFFFFFFF4` | `MICROS` | R | microseconds since start (memory.sv) |
| `0xFFFFFFF8` | `MILLIS` | R | milliseconds since start (memory.sv) |
| `0xFFFFFFFC` | `LEDS` | R/W | onboard LED brightness `0xLLRRGGBB` (memory.sv) |

New peripherals support word access only (`lw` / `sw`). The clock is 12 MHz,
so `TIMER_PERIOD = 12000` means one tick per millisecond.

## Source notes

The [control unit](rtl/control_unit.sv) adds a read strobe to the Project 1 design. The [GPIO](rtl/gpio.sv), [timer](rtl/timer.sv), [UART](rtl/uart.sv) and [matrix framebuffer](rtl/led_matrix.sv) use the addresses decoded in [`soc.sv`](rtl/soc.sv). We defined the same addresses in [`programs/mmio.inc`](programs/mmio.inc) for the assembly programs.

Brad supplied the memory module, pin constraints and [RV32I test](programs/brad/). The onboard LED PWM and time counters come from that memory module. The matrix reuses [`controller.sv`](rtl/controller.sv) and [`ws2812b.sv`](rtl/ws2812b.sv) from Brad's iceBlinkPico example via [MP3](../MP3/).
