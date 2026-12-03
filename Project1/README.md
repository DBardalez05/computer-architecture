# Project 1 = RV32I Processor

## Overview
For this project, we built a 32-bit RISC-V processor from scratch using SystemVerilog. Our processor that we made uses a muticycle design and runs RV32I instructions using the provided memory module.

## Main Source Files

- `cpu.sv` - Integrated CPU
- `control_unit.sv` - Finite state machine
- `instruction_decoder.sv` - Instruction decoder
- `program_counter.sv` - Program counter
- `instruction_register.sv` - Instruction register
- `datapath.sv` - Processor datapath
- `memory.sv` - Provided memory module

## Testing

Throughout the project, we created testbenches to make sure each of our modules worked before connecting them together. Once all of these modules worked and had a full CPU working, we ran three main tests, all of which passed:

- [Brad's RV32I Test](brad_test_results.txt)
- [Additional Memory and FENCE Test](extra_test_results.txt)
- [LED Program Test](led_test_results.txt)

## LED Program

To demonstrate that our CPU could run an assembly program, we created a program that cycles through six different LED colors with a 200 ms delay between each color.

- [LED Assembly Program](programs/asm/led_blink.s)
- [Simulation Results](led_test_results.txt)
