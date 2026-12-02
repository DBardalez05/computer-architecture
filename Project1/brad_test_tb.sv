`timescale 1ns/1ps

module brad_test_tb;

    logic clk = 1'b0;
    logic reset;
    logic [31:0] micros_at_load;
    int errors = 0;

    // Generate the clock
    always #5 clk = ~clk;

    // Connect our CPU and use Brad's test program
    cpu #(
        .IMEM_INIT_FILE_PREFIX("Project1/rv32i_test")
    ) dut (
        .clk(clk),
        .reset(reset)
    );
    // Check if a register contains the expected value
    task check_register(
        input int reg_num,
        input logic [31:0] expected
    );
        if (!$isunknown(expected) && dut.dp_module.rf.regs[reg_num] === expected) begin
            $display("PASS: x%0d = %h", reg_num, expected);
        end
        else begin
            $display("FAIL: x%0d = %h, expected %h",
                    reg_num, dut.dp_module.rf.regs[reg_num], expected);
            errors = errors + 1;
        end
    endtask

    // Save the timer value when the CPU reads from it
    always @(posedge clk) begin
        if (dut.cu_module.state == 4'd5 &&
            dut.dmem_address == 32'hFFFFFFF4) begin
            micros_at_load = dut.mem.micros;
        end
    end

    initial begin
        // Reset the CPU before executing the program
        reset = 1'b1;
        repeat (2) @(posedge clk);
        #1;
        reset = 1'b0;

        // Wait until the CPU finishes executing the program
        wait (dut.cu_module.state == 4'd9);
        #1;

        $display("CPU halted at PC = %h", dut.pc);
        // Check the expected register values from Brad's program
        check_register(0,  32'h00000000);
        check_register(1,  32'hFEDCBA98);
        check_register(2,  32'h0FEDCBA9);
        check_register(3,  32'hFFEDCBA9);
        check_register(4,  32'h00123456);
        check_register(5,  32'h00000002);
        check_register(6,  32'h00123458);
        check_register(7,  32'h00000002);
        check_register(8,  32'h0048D158);
        check_register(9,  32'h0048D15F);
        check_register(10, 32'h12346028);
        check_register(11, 32'h00000001);
        check_register(12, 32'h00000000);
        check_register(13, 32'h00001038);
        check_register(14, 32'h00001060);
        check_register(15, 32'h00000000);
        check_register(16, 32'h00001048);
        check_register(17, 32'h000000C0);
        check_register(18, 32'hC0C0C0C0);
        check_register(19, micros_at_load);
        check_register(20, 32'hFFFFC0C0);
        check_register(21, 32'h0000C0C0);
        check_register(22, 32'hFFFFFFC0);
        check_register(23, 32'h000000C0);

        // Check if the CPU stopped at the correct instruction address
        if (dut.pc === 32'h0000108C) begin
            $display("PASS: Final PC = %h", dut.pc);
        end
        else begin
            $display("FAIL: Final PC = %h", dut.pc);
            errors = errors + 1;
        end

        // Check if the store instructions correctly updated the LEDs
        if (dut.mem.leds === 32'hC0C0C0C0) begin
            $display("PASS: LED register = %h", dut.mem.leds);
        end
        else begin
            $display("FAIL: LED register = %h", dut.mem.leds);
            errors = errors + 1;
        end

        // Display the overall test results
        if (errors == 0) begin
            $display("ALL TESTS PASSED");
        end
        else begin
            $fatal(1, "%0d TESTS FAILED", errors);
        end

        $finish;

    end

    // Stop the simulation if the CPU gets stuck
    initial begin
        repeat (5000) @(posedge clk);
        $fatal(1, "TIMEOUT: CPU never reached HALT");
    end

endmodule