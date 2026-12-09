// led_matrix.sv - memory-mapped picture for the 8x8 WS2812B LED matrix.
//
// The CPU writes one color per pixel; this module keeps sending the whole
// picture to the matrix (32 times per second), so software only has to write
// the pixels that change.
//
// Registers (base address 0xFFFFFE00, word access only, WRITE ONLY):
//   pixel i (0-63) is at address 0xFFFFFE00 + 4*i
//   color format: 0x00RRGGBB  (e.g. 0x00200000 = dim red)
//   Pixels go row by row: pixel = 8 * row + column (checked on the board).
//
// Keep colors dim (0x10-0x40 per channel): 64 LEDs at full white draw about
// 3.8 A, far more than USB can give.
//
// Sending to the matrix reuses controller.sv and ws2812b.sv from MP3
// (originally from the iceBlinkPico led_matrix example).

module led_matrix (
    input  logic        clk,
    input  logic [5:0]  addr,       // pixel number 0-63
    input  logic        write,      // 1 for one clock when the CPU stores
    input  logic [31:0] wdata,      // 0x00RRGGBB
    output logic        data_out    // WS2812B data line
);

    // The picture: 64 colors of 24 bits (0xRRGGBB)
    logic [23:0] pixels [0:63];

    initial begin
        for (int i = 0; i < 64; i++)
            pixels[i] = 24'd0;      // start with all LEDs off
    end

    always_ff @(posedge clk) begin
        if (write)
            pixels[addr] <= wdata[23:0];
    end

    // ---------- Send the picture to the matrix (same as MP3) ----------
    logic [5:0]  pixel;             // pixel the controller is sending now
    logic [4:0]  frame;             // unused
    logic        load_sreg;
    logic        transmit_pixel;
    logic        shift;
    logic [23:0] pixel_color;
    logic [23:0] shift_reg = 24'd0;

    controller ctrl (
        .clk            (clk),
        .load_sreg      (load_sreg),
        .transmit_pixel (transmit_pixel),
        .pixel          (pixel),
        .frame          (frame)
    );

    // Look up the color of the pixel being sent
    always_ff @(posedge clk) begin
        pixel_color <= pixels[pixel];
    end

    // WS2812B LEDs expect green first, then red, then blue
    always_ff @(posedge clk) begin
        if (load_sreg)
            shift_reg <= {pixel_color[15:8], pixel_color[23:16], pixel_color[7:0]};
        else if (shift)
            shift_reg <= {shift_reg[22:0], 1'b0};
    end

    ws2812b driver (
        .clk         (clk),
        .serial_in   (shift_reg[23]),
        .transmit    (transmit_pixel),
        .ws2812b_out (data_out),
        .shift       (shift)
    );

endmodule
