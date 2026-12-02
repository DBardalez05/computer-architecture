`timescale 1ns/1ps

module extra_test_tb;

    logic clk = 1'b0;
    logic reset;
    logic fence_seen = 1'b0;
    int errors = 0;

    always #5 clk = ~clk;

    cpu #(
        .IMEM_INIT_FILE_PREFIX("Project1/extra_test")
    ) dut (
        .clk(clk),
        .reset(reset)
    );

    // Check the value inside a register
    task check_register(
        input int reg_num,
        input logic [31:0] expected
    );
        if (dut.dp_module.rf.regs[reg_num] === expected) begin
            $display("PASS: x%0d = %h", reg_num, expected);
        end
        else begin
            $display("FAIL: x%0d = %h, expected %h",
                     reg_num, dut.dp_module.rf.regs[reg_num],
                     expected);
            errors = errors + 1;
        end
    endtask

    // Make sure FENCE advances the PC without writing data
    always @(posedge clk) begin
        if (dut.cu_module.state == 4'd8) begin
            fence_seen = 1'b1;

            if (dut.reg_write_enable !== 1'b0 ||
                dut.dmem_wren !== 1'b0 ||
                dut.pc_write_enable !== 1'b1) begin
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

        wait (dut.cu_module.state == 4'd9);
        #1;

        // Check the results of our memory operations
        check_register(8, 32'hFFFFFFFF);
        check_register(5, 32'h034512FF);
        check_register(6, 32'hFFFFFFFF);
        check_register(7, 32'h00000345);

        // Verify that FENCE was executed
        if (!fence_seen) begin
            $display("FAIL: FENCE was not executed");
            errors = errors + 1;
        end

        // Verify the final PC
        if (dut.pc !== 32'h00001030) begin
            $display("FAIL: Final PC = %h", dut.pc);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("ALL EXTRA TESTS PASSED");
        else
            $fatal(1, "%0d TESTS FAILED", errors);

        $finish;
    end

    initial begin
        repeat (5000) @(posedge clk);
        $fatal(1, "TIMEOUT: CPU never reached HALT");
    end

endmodule