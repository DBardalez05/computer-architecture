// tb_led_matrix.sv - unit test for led_matrix.sv
//
// Writes a color into every pixel, then listens to the WS2812B data line and
// turns the pulses back into colors:
//   a short high pulse (5 clocks) is a 0 bit, a long one (10 clocks) is a 1.
//   24 bits per pixel, sent green, red, blue, most significant bit first.
//   A long low time means the frame is over.
// The first frame is ignored (it started before we wrote the pixels).

`timescale 1ns/1ps

module tb_led_matrix;

    logic        clk = 1'b0;
    logic [5:0]  addr = 6'd0;
    logic        write = 1'b0;
    logic [31:0] wdata = 32'd0;
    logic        data_out;

    always #5 clk = ~clk;

    led_matrix dut (
        .clk      (clk),
        .addr     (addr),
        .write    (write),
        .wdata    (wdata),
        .data_out (data_out)
    );

    // The color we write to pixel i
    function logic [23:0] color_of(input int i);
        return {i[7:0], 8'hA0 + i[7:0], 8'h10 + i[7:0]};    // 0xRRGGBB
    endfunction

    // ---------- Decode the data line ----------
    int high_clocks = 0;
    int low_clocks = 0;
    int bit_count = 0;
    int frames = 0;
    logic [23:0] received [0:63];
    logic [23:0] bits_grb;

    always @(posedge clk) begin
        if (data_out) begin
            high_clocks = high_clocks + 1;
            low_clocks = 0;
        end
        else begin
            if (high_clocks > 0) begin                  // a pulse just ended
                bits_grb = {bits_grb[22:0], (high_clocks >= 8)};
                bit_count = bit_count + 1;
                if (bit_count % 24 == 0)                // a whole pixel: GRB -> RGB
                    received[bit_count / 24 - 1] = {bits_grb[15:8], bits_grb[23:16], bits_grb[7:0]};
            end
            high_clocks = 0;
            low_clocks = low_clocks + 1;
            if (low_clocks == 1000 && bit_count > 0) begin  // frame over
                frames = frames + 1;
                if (frames == 2) check_frame();
                bit_count = 0;
            end
        end
    end

    task check_frame();
        int errors;
        errors = 0;
        if (bit_count != 64 * 24) begin
            $display("FAIL: frame had %0d bits, expected %0d", bit_count, 64 * 24);
            errors = errors + 1;
        end
        for (int i = 0; i < 64; i++) begin
            if (received[i] !== color_of(i)) begin
                $display("FAIL: pixel %0d = %h, expected %h", i, received[i], color_of(i));
                errors = errors + 1;
            end
        end
        if (errors == 0)
            $display("ALL LED MATRIX TESTS PASSED (64 pixels, %0d bits)", bit_count);
        else
            $fatal(1, "%0d LED MATRIX TESTS FAILED", errors);
        $finish;
    endtask

    // ---------- Write the picture ----------
    initial begin
        for (int i = 0; i < 64; i++) begin
            @(negedge clk);
            addr  = i;
            wdata = {8'd0, color_of(i)};
            write = 1'b1;
        end
        @(negedge clk);
        write = 1'b0;
    end

    initial begin
        repeat (1000000) @(posedge clk);
        $fatal(1, "TIMEOUT: did not receive two frames");
    end

endmodule
