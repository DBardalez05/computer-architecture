// top.sv - FPGA top level for the iceBlinkPico board.
//
// Connects soc.sv to the board's pins (names come from iceBlinkPico.pcf)
// and creates a reset pulse right after the FPGA starts.
//
//   Onboard LEDs  LED, RGB_R, RGB_G, RGB_B   (active low)
//   Button        SW                          (active low)
//   LED matrix    _45a (data; _48b carries the same data)
//   GPIO outputs  left header: _31b _29b _37a _36b _39a _38b _41a _42b
//                 (pins_out bit 0 ... bit 7)
//   UART          _20a = TX (to USB-UART RXD), _18a = RX (from USB-UART TXD)

module top #(
    parameter PROGRAM = "build/program"     // Makefile puts the chosen program here
)(
    input  logic clk,                       // 12 MHz
    input  logic SW,

    output logic LED,
    output logic RGB_R,
    output logic RGB_G,
    output logic RGB_B,

    output logic _48b,
    output logic _45a,

    output logic _31b,
    output logic _29b,
    output logic _37a,
    output logic _36b,
    output logic _39a,
    output logic _38b,
    output logic _41a,
    output logic _42b,

    output logic _20a,
    input  logic _18a
);

    // ---------- Power-on reset ----------
    // Flip-flops start at 0 when the FPGA is programmed. Count to 15 and keep
    // the CPU in reset until then.
    logic [3:0] reset_counter = 4'd0;
    logic       reset;

    always_ff @(posedge clk) begin
        if (reset_counter != 4'd15)
            reset_counter <= reset_counter + 1;
    end

    assign reset = (reset_counter != 4'd15);

    // ---------- The microcontroller ----------
    logic       led, red, green, blue;
    logic [7:0] gpio_out;
    logic       matrix_data;

    soc #(
        .PROGRAM  (PROGRAM),
        .CLK_FREQ (12000000)
    ) soc_module (
        .clk         (clk),
        .reset       (reset),
        .led         (led),
        .red         (red),
        .green       (green),
        .blue        (blue),
        .button      (~SW),                 // SW is 0 when pressed
        .gpio_out    (gpio_out),
        .uart_rx     (_18a),
        .uart_tx     (_20a),
        .matrix_data (matrix_data)
    );

    // ---------- Pins ----------
    assign LED   = ~led;                    // onboard LEDs are active low
    assign RGB_R = ~red;
    assign RGB_G = ~green;
    assign RGB_B = ~blue;

    // The matrix is wired to _45a. Both pins carry the same (not inverted)
    // data, so either one works. Inverted data would make every LED full white.
    assign _48b = matrix_data;
    assign _45a = matrix_data;

    assign {_42b, _41a, _38b, _39a, _36b, _37a, _29b, _31b} = gpio_out;

endmodule
