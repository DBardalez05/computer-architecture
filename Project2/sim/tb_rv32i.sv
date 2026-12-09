// tb_rv32i.sv - Brad's RV32I test (his hex files, unchanged) on the Project 2 soc.
// Same checks as Project1/brad_test_tb.sv: if this passes, splitting the
// memory out of the CPU did not break anything.

`timescale 1ns/1ps

module tb_rv32i;

    logic clk = 1'b0;
    logic reset;
    logic [31:0] micros_at_load;
    int errors = 0;

    always #5 clk = ~clk;

    soc #(.PROGRAM("programs/brad/rv32i_test")) dut (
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

    // Remember the micros value the CPU reads (lw x19, -12(x0))
    always @(negedge clk) begin
        if (dut.dmem_rden && dut.dmem_address == 32'hFFFFFFF4)
            micros_at_load = dut.mem.micros;
    end

    initial begin
        reset = 1'b1;
        repeat (2) @(posedge clk);
        #1;
        reset = 1'b0;

        wait (dut.cpu.cu_module.state == 4'd9);     // HALT
        #1;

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

        if (dut.cpu.pc_module.pc === 32'h0000108C)
            $display("PASS: final PC = %h", dut.cpu.pc_module.pc);
        else begin
            $display("FAIL: final PC = %h, expected 0000108c", dut.cpu.pc_module.pc);
            errors = errors + 1;
        end

        if (dut.mem.leds === 32'hC0C0C0C0)
            $display("PASS: LED register = %h", dut.mem.leds);
        else begin
            $display("FAIL: LED register = %h, expected c0c0c0c0", dut.mem.leds);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("ALL RV32I TESTS PASSED");
        else
            $fatal(1, "%0d RV32I TESTS FAILED", errors);
        $finish;
    end

    initial begin
        repeat (5000) @(posedge clk);
        $fatal(1, "TIMEOUT: CPU never reached HALT");
    end

endmodule
