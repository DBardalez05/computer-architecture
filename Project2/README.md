# Project 2 - RISC-V Microcontroller on the iceBlinkPico

Our Project 1 RV32I CPU, turned into a small microcontroller: programs use
ordinary `lw` / `sw` instructions to control a timer, a button, GPIO pins,
the onboard LEDs, an 8x8 RGB LED matrix and (soon) a UART.

## Folders

| Folder | What is inside |
|---|---|
| `rtl/` | The hardware (SystemVerilog) |
| `sim/` | Testbenches |
| `programs/` | RISC-V assembly programs, `mmio.inc` holds the peripheral addresses |
| `tools/assemble.py` | Our own small assembler (`.s` -> the hex files `memory.sv` loads) |
| `build/` | Generated files (made by `make`, safe to delete) |

### Hardware files

| File | Role | Origin |
|---|---|---|
| `top.sv` | FPGA pins and power-on reset | new |
| `soc.sv` | Connects CPU, memory and peripherals; the address map lives here | new |
| `core.sv` | The CPU = Project 1 `cpu.sv` without the memory | from Project 1 |
| `control_unit.sv` | FSM; one new output `dmem_rden` (1 during a load) | Project 1, comments tidied |
| `instruction_decoder.sv` | Instruction -> control signals | Project 1, shortened (unused outputs removed) |
| `program_counter.sv`, `instruction_register.sv`, `datapath.sv` | CPU parts | Project 1, unchanged |
| `memory.sv` | Memory + LED PWM + millis/micros | provided file, shortened from 463 to 212 lines, same behavior |
| `timer.sv` | Programmable timer | new |
| `gpio.sv` | Button input, 8 output pins | new |
| `led_matrix.sv` | 64-pixel picture memory for the WS2812B matrix | new |
| `controller.sv`, `ws2812b.sv` | WS2812B sender | from MP3 (unused frame counter removed) |
| `uart.sv` | Serial port | **placeholder, David** |

## How to run

```sh
source ~/oss-cad-suite/environment      # puts yosys, iverilog, ... on the PATH
cd Project2

make test                               # all simulations, must end with ALL SIMULATIONS PASSED
make prog                               # build + upload programs/matrix_demo.s
make prog PROGRAM=timer_blink           # build + upload another program
```

`make` alone only builds `build/top.bin`. Resource use and timing are in
`build/nextpnr.log` (look for "Device utilisation" and "Max frequency").

## Memory map

All peripheral addresses fit in a 12-bit negative offset, so a program can
reach them from `x0` with one instruction: `sw t0, TIMER_CTRL(x0)`.
The names below are defined in `programs/mmio.inc`.

| Address | Name | R/W | Meaning |
|---|---|---|---|
| `0x00000000-0x00000FFF` | | R/W | data memory (4 kB) |
| `0x00001000-0x00001FFF` | | R | instruction memory (4 kB), programs start at `0x1000` |
| `0xFFFFFE00 + 4*i` | `MATRIX` | W | LED matrix pixel i = 8*row + column, color `0x00RRGGBB` |
| `0xFFFFFF00` | `GPIO_OUT` | R/W | bits 7-0 drive the 8 GPIO pins |
| `0xFFFFFF04` | `GPIO_IN` | R | bit 0 = button SW (1 = pressed) |
| `0xFFFFFF10` | `UART_TX` | W | send a byte |
| `0xFFFFFF14` | `UART_RX` | R | received byte (a load removes it) |
| `0xFFFFFF18` | `UART_STATUS` | R | bit 0 TX busy, bit 1 RX ready, bit 2 RX lost |
| `0xFFFFFF20` | `TIMER_CTRL` | R/W | bit 0 = enable |
| `0xFFFFFF24` | `TIMER_PERIOD` | R/W | clocks between ticks |
| `0xFFFFFF28` | `TIMER_COUNT` | R | current count |
| `0xFFFFFF2C` | `TIMER_FLAG` | R/W | 1 after a tick; write any value to clear |
| `0xFFFFFFF4` | `MICROS` | R | microseconds since start (memory.sv) |
| `0xFFFFFFF8` | `MILLIS` | R | milliseconds since start (memory.sv) |
| `0xFFFFFFFC` | `LEDS` | R/W | onboard LED brightness `0xLLRRGGBB` (memory.sv) |

New peripherals support word access only (`lw` / `sw`). The clock is 12 MHz,
so `TIMER_PERIOD = 12000` means one tick per millisecond.

## How the peripherals connect

`memory.sv` ignores stores to addresses it does not know and reads them as 0,
so the CPU's data bus goes to memory.sv and to every peripheral at the same
time. `soc.sv` decides from the address which peripheral is meant and gives
each one the same signals:

| Signal | Meaning |
|---|---|
| `addr` | register number inside the peripheral (address bits 3:2) |
| `write` | 1 for exactly one clock when the CPU stores to it |
| `read` | 1 for exactly one clock when the CPU loads from it (needed only if reading changes something, like UART RX) |
| `wdata` | the value being stored |
| `rdata` | the value of register `addr`, no clock needed |

`memory.sv` answers a load one clock late, so `soc.sv` also delays the
peripherals' `rdata` by one clock. Peripherals do not have to think about
timing. `timer.sv` and `gpio.sv` are short examples of the pattern.

**To add a peripheral:** write a module with these ports, add an `is_...`
line, an instance and one line in the `rdata` choice in `soc.sv`, then add
its addresses to `mmio.inc`.

## Board wiring

| What | Pin (from `iceBlinkPico.pcf`) |
|---|---|
| LED matrix data | `_45a` (`_48b` carries the same signal) |
| GPIO out bit 0..7 | `_31b _29b _37a _36b _39a _38b _41a _42b` (left header) |
| UART TX (to the adapter's RXD) | `_20a` |
| UART RX (from the adapter's TXD) | `_18a` |
| Button | `SW` (onboard) |

Keep LED matrix colors dim (`0x10`-`0x40` per channel): 64 LEDs at full
white need about 3.8 A, much more than USB gives. The UART needs a 3.3 V
USB-to-UART adapter (CP2102 / CH340); connect GND too, but not its VCC.

## Programs

| Program | What it does | Tested |
|---|---|---|
| `matrix_demo.s` | A dot runs over the matrix (timer, 100 ms per step); each button press changes its color | simulation |
| `timer_blink.s` | Onboard red LED blinks using the timer | simulation |
| `button.s` | Button held: green LED and all GPIO pins on | simulation |
| `uart_echo.s` | Sends back every byte received (first UART board test) | needs the UART |
| `led_blink.s` | Project 1 color cycle (uses `millis`), good first board test | Project 1 |
| `io_test.s` | Touches every peripheral, checked by `sim/tb_io.sv` | `make test` |
| `rv32i_test.s`, `extra_test.s` | Project 1 tests, run again on the new soc | `make test` |

`rv32i_test.s` is Brad's test with two edits that keep the machine code
identical: `0xA98` is written as `-1384`, and the three words the `blt` jumps
over are written as `.word 0`. The assembler output for `rv32i_test.s`,
`extra_test.s` and `led_blink.s` matches Project 1's hex files byte for byte.

## Tests

| Testbench | Checks |
|---|---|
| `tb_timer` | timer registers, tick spacing, clearing the flag |
| `tb_led_matrix` | writes 64 colors, decodes the WS2812B signal, compares every pixel |
| `tb_rv32i` | Brad's RV32I test on the soc (same checks as Project 1) |
| `tb_extra` | Project 1 memory + FENCE test on the soc |
| `tb_io` | `io_test.s`: every peripheral through real `lw` / `sw`, and that `read` pulses once per load |

## Status

- Done: CPU split from memory, `dmem_rden`, address decoding, timer, GPIO,
  LED matrix, FPGA top level, assembler, programs, testbenches.
  All simulations pass. The design builds for the FPGA: about 36% of the
  logic, 22 of 30 RAM blocks, max frequency about 22 MHz (needs 12 MHz).
- On the board: `matrix_demo.s` runs, and the button changes the color: the
  CPU, timer, LED matrix and button all work on the FPGA. The 8 GPIO output
  pins have not been checked (nothing is connected to them yet).
- UART (`rtl/uart.sv`): David. The ports, registers and pins are already
  connected; see the comment at the top of the file.
- Stretch goals: PWM on the onboard LEDs already comes with `memory.sv`.
  Loading programs over UART comes after the UART works.
