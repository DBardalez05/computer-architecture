// tb_io.sv - runs programs/io_test.s on the whole soc and checks that every
// peripheral can be written and read by real RISC-V loads and stores.

`timescale 1ns/1ps

module tb_io;

    logic clk = 1'b0;
    logic reset;
    logic [7:0] gpio_out;
    int errors = 0;
    int gpio_reads = 0;

    always #5 clk = ~clk;

    soc #(.PROGRAM("build/io_test")) dut (
        .clk         (clk),
        .reset       (reset),
        .led         (),
        .red         (),
        .green       (),
        .blue        (),
        .button      (1'b1),            // hold the button down
        .gpio_out    (gpio_out),
        .uart_rx     (1'b1),
        .uart_tx     (),
        .matrix_data ()
    );

    task check(input string name, input logic [31:0] actual, input logic [31:0] expected);
        if (actual === expected) begin
            $display("PASS: %s = %h", name, actual);
        end
        else begin
            $display("FAIL: %s = %h, expected %h", name, actual, expected);
            errors = errors + 1;
        end
    endtask

    // The program loads from GPIO exactly twice. If dmem_rden works, the GPIO
    // read strobe must be 1 for exactly two clocks.
    always @(posedge clk) begin
        if (dut.gpio_module.read)
            gpio_reads = gpio_reads + 1;
    end

    initial begin
        reset = 1'b1;
        repeat (2) @(posedge clk);
        #1;
        reset = 1'b0;

        wait (dut.cpu.cu_module.state == 4'd9);     // HALT
        #1;

        check("a0 GPIO_OUT read back",  dut.cpu.dp_module.rf.regs[10], 32'h000000A5);
        check("a1 GPIO_IN (button)",    dut.cpu.dp_module.rf.regs[11], 32'h00000001);
        check("a2 TIMER_PERIOD",        dut.cpu.dp_module.rf.regs[12], 32'd50);
        check("a3 TIMER_FLAG before",   dut.cpu.dp_module.rf.regs[13], 32'd0);
        check("a4 TIMER_FLAG cleared",  dut.cpu.dp_module.rf.regs[14], 32'd0);
        check("a6 data memory",         dut.cpu.dp_module.rf.regs[16], 32'h00000055);
        check("a7 onboard LEDS",        dut.cpu.dp_module.rf.regs[17], 32'h01020304);
        check("GPIO pins",              {24'd0, gpio_out},             32'h000000A5);
        check("matrix pixel 5",         {8'd0, dut.matrix_module.pixels[5]}, 32'h00123456);
        check("GPIO read strobes",      gpio_reads,                    32'd2);

        if (dut.cpu.dp_module.rf.regs[15] < 50) begin
            $display("PASS: a5 TIMER_COUNT = %0d (< 50)", dut.cpu.dp_module.rf.regs[15]);
        end
        else begin
            $display("FAIL: a5 TIMER_COUNT = %0d, expected < 50", dut.cpu.dp_module.rf.regs[15]);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("ALL IO TESTS PASSED");
        else
            $fatal(1, "%0d IO TESTS FAILED", errors);
        $finish;
    end

    initial begin
        repeat (5000) @(posedge clk);
        $fatal(1, "TIMEOUT: CPU never reached HALT");
    end

endmodule
