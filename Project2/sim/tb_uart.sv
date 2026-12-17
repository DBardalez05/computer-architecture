`timescale 1ns/1ps

module tb_uart;

    logic clk = 0;
    logic reset = 1;
    logic rx = 1;
    logic tx;

    logic [1:0] addr = 0;
    logic write = 0;
    logic read = 0;
    logic [31:0] wdata = 0;
    logic [31:0] rdata;

    localparam CLKS_PER_BIT = 104;

    uart dut (
        .clk(clk),
        .reset(reset),
        .addr(addr),
        .write(write),
        .read(read),
        .wdata(wdata),
        .rdata(rdata),
        .rx(rx),
        .tx(tx)
    );

    // 12 MHz clock
    always #41.667 clk = ~clk;

    // Simulate an incoming UART message
    task send_byte(input logic [7:0] data);
        begin
            rx = 0;
            repeat (CLKS_PER_BIT) @(negedge clk);

            for (integer i = 0; i < 8; i++) begin
                rx = data[i];
                repeat (CLKS_PER_BIT) @(negedge clk);
            end

            rx = 1;
            repeat (CLKS_PER_BIT) @(negedge clk);
        end
    endtask

    initial begin

        $dumpfile("build/uart.vcd");
        $dumpvars(0, tb_uart);

        repeat (5) @(negedge clk);
        reset = 0;

        // Test 1: Initial state
        addr = 2;
        #1;

        if (tx !== 1 || rdata !== 0)
            $fatal(1, "Reset failed");

        $display("PASS: Reset");

        // Test 2: Transmit A
        addr = 0;
        wdata = 8'h41;
        write = 1;
        @(negedge clk);
        write = 0;

        addr = 2;
        #1;

        if (tx !== 0 || rdata[0] !== 1)
            $fatal(1, "TX start failed");

        repeat (CLKS_PER_BIT) @(negedge clk);

        for (integer i = 0; i < 8; i++) begin
            if (tx !== wdata[i])
                $fatal(1, "Wrong TX bit %0d", i);

            repeat (CLKS_PER_BIT) @(negedge clk);
        end

        if (tx !== 1 || rdata[0] !== 1)
            $fatal(1, "TX stop failed");

        repeat (CLKS_PER_BIT) @(negedge clk);

        if (rdata[0] !== 0)
            $fatal(1, "TX still busy");

        $display("PASS: Transmission");

        // Test 3: Receive A
        send_byte(8'h41);

        addr = 2;
        #1;

        if (rdata[1] !== 1)
            $fatal(1, "RX not ready");

        addr = 1;
        #1;

        if (rdata !== 32'h41)
            $fatal(1, "Wrong received data");

        $display("PASS: Reception");

        // Test 4: CPU reads the received byte
        read = 1;
        @(negedge clk);
        read = 0;

        addr = 2;
        #1;

        if (rdata[1] !== 0)
            $fatal(1, "RX ready did not clear");

        $display("PASS: CPU read");

        // Test 5: Receive two bytes without reading
        send_byte(8'h41);
        send_byte(8'h42);

        addr = 2;
        #1;

        if (rdata[2] !== 1)
            $fatal(1, "Overrun not detected");

        addr = 1;
        #1;

        if (rdata !== 32'h41)
            $fatal(1, "First byte overwritten");

        $display("PASS: Receive overrun");

        $display("ALL UART TESTS PASSED");
        $finish;

    end

endmodule