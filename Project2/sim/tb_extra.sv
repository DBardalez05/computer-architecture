// tb_extra.sv - the extra memory + FENCE test from Project 1 on the soc.
// Same checks as Project1/extra_test_tb.sv.

`timescale 1ns/1ps

module tb_extra;

    logic clk = 1'b0;
    logic reset;
    logic fence_seen = 1'b0;
    int errors = 0;

    always #5 clk = ~clk;

    soc #(.PROGRAM("build/extra_test")) dut (
        .clk         (clk),
        .reset       (reset),
        .led         (),
        .red         (),
        .green       (),
        .blue        (),
        .button      (1'b0),
        .gpio_out    (),
        .uart_rx     (1'b1),
        .uart_tx     (),
        .matrix_data ()
    );

    task check_register(input int reg_num, input logic [31:0] expected);
        if (dut.cpu.dp_module.rf.regs[reg_num] === expected) begin
            $display("PASS: x%0d = %h", reg_num, expected);
        end
        else begin
            $display("FAIL: x%0d = %h, expected %h",
                     reg_num, dut.cpu.dp_module.rf.regs[reg_num], expected);
            errors = errors + 1;
        end
    endtask

    // FENCE must move the PC on without writing a register or memory
    always @(posedge clk) begin
        if (dut.cpu.cu_module.state == 4'd8) begin     // FENCE
            fence_seen = 1'b1;
            if (dut.cpu.reg_write_enable !== 1'b0 ||
                dut.cpu.dmem_wren !== 1'b0 ||
                dut.cpu.pc_write_enable !== 1'b1) begin
                $display("FAIL: FENCE control signals");
                errors = errors + 1;
            end
        end
    end

    initial begin
        reset = 1'b1;
        repeat (2) @(posedge clk);
        #1;
        reset = 1'b0;

        wait (dut.cpu.cu_module.state == 4'd9);     // HALT
        #1;

        check_register(8, 32'hFFFFFFFF);
        check_register(5, 32'h034512FF);
        check_register(6, 32'hFFFFFFFF);
        check_register(7, 32'h00000345);

        if (!fence_seen) begin
            $display("FAIL: FENCE was not executed");
            errors = errors + 1;
        end

        if (dut.cpu.pc_module.pc !== 32'h00001030) begin
            $display("FAIL: final PC = %h, expected 00001030", dut.cpu.pc_module.pc);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("ALL EXTRA TESTS PASSED");
        else
            $fatal(1, "%0d EXTRA TESTS FAILED", errors);
        $finish;
    end

    initial begin
        repeat (5000) @(posedge clk);
        $fatal(1, "TIMEOUT: CPU never reached HALT");
    end

endmodule
