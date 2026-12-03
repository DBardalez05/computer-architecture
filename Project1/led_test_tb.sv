`timescale 1ns/1ps

module led_test_tb;

    logic clk = 1'b0;
    logic reset;

    logic [31:0] expected [0:6];
    logic [31:0] last_millis;
    logic [31:0] elapsed;

    int count = 0;

    // Simulate at 2 MHz to reduce simulation runtime
    always #250 clk = ~clk;

    cpu #(
        .IMEM_INIT_FILE_PREFIX("Project1/programs/hex/led_blink")
    ) dut (
        .clk(clk),
        .reset(reset)
    );

    // Match the memory timer to our simulated clock
    defparam dut.mem.CLK_FREQ = 2000000;

    initial begin
        // Expected LED register values
        expected[0] = 32'h00FF0000; // Red
        expected[1] = 32'hFFFFFF00; // Yellow
        expected[2] = 32'h0000FF00; // Green
        expected[3] = 32'hFF00FFFF; // Cyan
        expected[4] = 32'h000000FF; // Blue
        expected[5] = 32'hFFFF00FF; // Magenta
        expected[6] = 32'h00FF0000; // Red again

        // Reset CPU
        reset = 1'b1;
        repeat (2) @(posedge clk);
        #1;
        reset = 1'b0;
    end

    // Monitor writes to the LED peripheral
    always @(posedge clk) begin
        if (!reset && dut.dmem_wren &&
            dut.dmem_address == 32'hFFFFFFFC) begin

            // Check the color
            if (dut.dmem_data_in !== expected[count])
                $fatal(1, "FAIL: Incorrect LED color");

            // Check the delay between colors
            if (count > 0) begin
                elapsed = dut.mem.millis - last_millis;

                if (elapsed < 200 || elapsed > 201)
                    $fatal(1, "FAIL: Incorrect LED delay");

                $display("PASS: Color %0d = %h, delay = %0d ms",
                         count, dut.dmem_data_in, elapsed);
            end
            else begin
                $display("PASS: Color %0d = %h",
                         count, dut.dmem_data_in);
            end

            last_millis = dut.mem.millis;
            count = count + 1;

            if (count == 7) begin
                $display("ALL LED TESTS PASSED");
                $finish;
            end
        end
    end

    // Timeout
    initial begin
        repeat (2600000) @(posedge clk);
        $fatal(1, "TIMEOUT: LED sequence incomplete");
    end

endmodule