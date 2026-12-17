`timescale 1ns/1ps

module tb_uart_loopback;

    logic clk = 0;
    logic reset = 1;
    logic button = 0;
    logic connected = 1;

    logic tx;
    logic red;
    logic green;
    logic blue;

    // 12 MHz clock
    always #41.667 clk = ~clk;

    soc #(
        .PROGRAM("build/uart_loopback")
    ) dut (
        .clk(clk),
        .reset(reset),
        .button(button),
        .uart_rx(connected ? tx : 1'b1),
        .uart_tx(tx),
        .red(red),
        .green(green),
        .blue(blue)
    );

    // Simulate pressing and releasing the button
    task automatic press_release;
        begin

            button = 1;

            wait (blue === 1'b1);

            repeat (100) @(negedge clk);

            button = 0;

            wait (green === 1'b1 || red === 1'b1);

            if (green !== connected || red !== !connected)
                $fatal(1, "Incorrect LED output");

            $display("PASS: Connected = %b, Red = %b, Green = %b",
                     connected, red, green);

            repeat (100) @(negedge clk);

        end
    endtask

    initial begin

        $dumpfile("build/uart_loopback.vcd");
        $dumpvars(1, tb_uart_loopback);

        // Reset processor
        repeat (8) @(negedge clk);
        reset = 0;

        repeat (100) @(negedge clk);

        // Test 1: TX connected to RX
        press_release();

        // Test 2: TX disconnected from RX
        connected = 0;
        press_release();

        $display("ALL LOOPBACK TESTS PASSED");

        $finish;

    end

    // Stop simulation if processor gets stuck
    initial begin
        #6000000;
        $fatal(1, "Loopback timeout");
    end

endmodule