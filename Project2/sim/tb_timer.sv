// tb_timer.sv - unit test for timer.sv

`timescale 1ns/1ps

module tb_timer;

    logic        clk = 1'b0;
    logic        reset;
    logic [1:0]  addr = 2'd0;
    logic        write = 1'b0;
    logic [31:0] wdata = 32'd0;
    logic [31:0] rdata;
    int errors = 0;
    int clocks;

    localparam CTRL = 2'd0, PERIOD = 2'd1, COUNT = 2'd2, FLAG = 2'd3;

    always #5 clk = ~clk;

    timer dut (
        .clk   (clk),
        .reset (reset),
        .addr  (addr),
        .write (write),
        .read  (1'b0),
        .wdata (wdata),
        .rdata (rdata)
    );

    // Do what one "sw" does: write for exactly one clock
    task bus_write(input logic [1:0] a, input logic [31:0] d);
        @(negedge clk);
        addr  = a;
        wdata = d;
        write = 1'b1;
        @(negedge clk);
        write = 1'b0;
    endtask

    task check(input string name, input logic [31:0] actual, input logic [31:0] expected);
        if (actual === expected)
            $display("PASS: %s = %0d", name, actual);
        else begin
            $display("FAIL: %s = %0d, expected %0d", name, actual, expected);
            errors = errors + 1;
        end
    endtask

    // Read register a (rdata needs no clock) and check its value
    task check_reg(input string name, input logic [1:0] a, input logic [31:0] expected);
        addr = a;
        #1;
        check(name, rdata, expected);
    endtask

    // Count clocks until FLAG becomes 1
    task clocks_until_flag();
        clocks = 0;
        addr = FLAG;
        #1;
        while (rdata[0] == 1'b0) begin
            @(posedge clk);
            #1;
            clocks = clocks + 1;
        end
    endtask

    initial begin
        reset = 1'b1;
        repeat (2) @(posedge clk);
        @(negedge clk);
        reset = 1'b0;

        // Registers start at 0
        check_reg("CTRL after reset", CTRL, 0);
        check_reg("FLAG after reset", FLAG, 0);

        // PERIOD can be read back
        bus_write(PERIOD, 5);
        check_reg("PERIOD", PERIOD, 5);

        // Disabled: the count stays at 0
        repeat (10) @(posedge clk);
        #1;
        check_reg("COUNT while disabled", COUNT, 0);

        // Enabled: a tick every 5 clocks
        bus_write(CTRL, 1);
        clocks_until_flag();
        check("clocks to first tick", clocks, 5);   // PERIOD = 5 clocks per tick

        bus_write(FLAG, 0);                          // clear (1 clock)
        check_reg("FLAG after clear", FLAG, 0);
        clocks_until_flag();
        check("clocks to next tick", clocks, 4);    // 5 clocks per tick, 1 spent clearing

        // Disable: count goes back to 0 on the next clock
        bus_write(CTRL, 0);
        @(posedge clk);
        check_reg("COUNT after disable", COUNT, 0);

        if (errors == 0)
            $display("ALL TIMER TESTS PASSED");
        else
            $fatal(1, "%0d TIMER TESTS FAILED", errors);
        $finish;
    end

endmodule
