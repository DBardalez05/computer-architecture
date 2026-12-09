# Project 2 Makefile - run every command from the Project2 folder.
#
#   make test                       run all simulations
#   make                            build the FPGA bitstream (build/top.bin)
#   make prog                       build it and upload it to the board
#   make prog PROGRAM=timer_blink   choose another program from programs/
#   make clean                      delete build/
#
# The tools (yosys, nextpnr-ice40, icepack, iverilog, dfu-util) come from
# oss-cad-suite: first run   source ~/oss-cad-suite/environment

PROGRAM ?= matrix_demo

# Hardware files. top.sv is only for the FPGA, so simulations leave it out.
RTL_SIM = rtl/soc.sv rtl/core.sv rtl/control_unit.sv rtl/instruction_decoder.sv \
          rtl/program_counter.sv rtl/instruction_register.sv rtl/datapath.sv \
          rtl/memory.sv rtl/gpio.sv rtl/uart.sv rtl/timer.sv \
          rtl/led_matrix.sv rtl/controller.sv rtl/ws2812b.sv
RTL = rtl/top.sv $(RTL_SIM)

TESTS = tb_timer tb_led_matrix tb_rv32i tb_extra tb_io

.PHONY: bitstream prog test programs clean $(TESTS)

# ---------------- FPGA ----------------

bitstream:
	mkdir -p build
	python3 tools/assemble.py programs/$(PROGRAM).s build/program
	yosys -q -l build/yosys.log -p "read_verilog -sv $(RTL); synth_ice40 -top top -json build/top.json"
	nextpnr-ice40 -q -l build/nextpnr.log --up5k --package sg48 --json build/top.json \
	    --pcf iceBlinkPico.pcf --asc build/top.asc
	icepack build/top.asc build/top.bin
	@echo "Built build/top.bin running programs/$(PROGRAM).s"

# After the upload the board restarts and leaves USB, so dfu-util often ends
# with "error resetting after download". That is fine: we only check that the
# download itself finished.
prog: bitstream
	dfu-util --device 1d50:6146 --alt 0 -D build/top.bin -R 2>&1 | tee build/dfu.log
	@grep -q "Download done" build/dfu.log && echo "Upload OK" || (echo "Upload FAILED"; exit 1)

# ---------------- Simulation ----------------

# Assemble every program into build/ (the testbenches load them from there)
programs:
	mkdir -p build
	for file in programs/*.s; do \
	    python3 tools/assemble.py $$file build/$$(basename $$file .s) || exit 1; \
	done

test: $(TESTS)
	@echo "ALL SIMULATIONS PASSED"

$(TESTS): programs
	iverilog -g2012 -s $@ -o build/$@.vvp sim/$@.sv $(RTL_SIM)
	vvp -n build/$@.vvp

clean:
	rm -rf build
