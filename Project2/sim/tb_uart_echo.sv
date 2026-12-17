`timescale 1ns/1ps

module tb_uart_echo;

    logic clk = 0;
    logic reset = 1;
    logic uart_rx = 1;
    logic uart_tx;

    localparam realtime BIT_TIME = 1.0e9 / 115200.0;

    // 12 MHz clock
    always #41.667 clk = ~clk;

    soc #(
        .PROGRAM("build/uart_echo")
    ) dut (
        .clk(clk),
        .reset(reset),
        .button(1'b0),
        .uart_rx(uart_rx),
        .uart_tx(uart_tx)
    );

    // Send a byte and check what the CPU sends back
    task automatic check_echo(input logic [7:0] data);

        logic [7:0] received;

        begin

            if (uart_tx !== 1)
                $fatal(1, "TX should be idle");

            fork

                // Send data to the processor
                begin
                    uart_rx = 0;
                    #(BIT_TIME);

                    for (integer i = 0; i < 8; i++) begin
                        uart_rx = data[i];
                        #(BIT_TIME);
                    end

                    uart_rx = 1;
                    #(BIT_TIME);
                end

                // Receive the processor's response
                begin
                    @(negedge uart_tx);

                    #(BIT_TIME / 2);

                    if (uart_tx !== 0)
                        $fatal(1, "Invalid start bit");

                    for (integer i = 0; i < 8; i++) begin
                        #(BIT_TIME);
                        received[i] = uart_tx;
                    end

                    #(BIT_TIME);

                    if (uart_tx !== 1)
                        $fatal(1, "Invalid stop bit");

                    if (received !== data)
                        $fatal(1, "Sent %h, received %h",
                               data, received);

                    $display("PASS: Sent %h, received %h",
                             data, received);

                    #(BIT_TIME);
                end

            join

        end
    endtask

    initial begin

        $dumpfile("build/uart_echo.vcd");
        $dumpvars(1, tb_uart_echo);
        $dumpvars(0, dut.uart_module);

        // Reset processor
        repeat (8) @(negedge clk);
        reset = 0;

        repeat (100) @(negedge clk);

        // Test different bit patterns
        check_echo(8'h41);
        check_echo(8'h00);
        check_echo(8'hA6);
        check_echo(8'hFF);

        $display("ALL CPU ECHO TESTS PASSED");

        $finish;

    end

    // Stop simulation if the CPU never responds
    initial begin
        #1500000;
        $fatal(1, "UART echo timeout");
    end

endmodule