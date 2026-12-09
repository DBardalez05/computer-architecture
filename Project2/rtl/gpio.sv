// gpio.sv - general purpose inputs and outputs.
//
// Registers (base address 0xFFFFFF00, word access only):
//   addr 0  OUT  R/W  bits 7-0 drive 8 header pins (1 = 3.3 V, 0 = 0 V)
//   addr 1  IN   R    bit 0 = button SW (1 = pressed)
//
// The button is not debounced: if a program needs a clean press, it should
// read it again a few milliseconds later.

module gpio (
    input  logic        clk,
    input  logic        reset,
    input  logic [1:0]  addr,
    input  logic        write,
    input  logic        read,       // unused: reading has no side effect
    input  logic [31:0] wdata,
    output logic [31:0] rdata,

    input  logic        button,     // 1 = pressed (top.sv already inverted it)
    output logic [7:0]  pins_out
);

    localparam OUT = 2'd0;
    localparam IN  = 2'd1;

    // The button changes at any time, not in step with our clock.
    // Passing it through two flip-flops (a "synchronizer") keeps the CPU
    // from ever seeing a half-changed value.
    logic button_sync1;
    logic button_sync2;

    always_ff @(posedge clk) begin
        button_sync1 <= button;
        button_sync2 <= button_sync1;
    end

    always_ff @(posedge clk) begin
        if (reset)
            pins_out <= 8'd0;
        else if (write && addr == OUT)
            pins_out <= wdata[7:0];
    end

    always_comb begin
        case (addr)
            OUT:     rdata = {24'd0, pins_out};
            IN:      rdata = {31'd0, button_sync2};
            default: rdata = 32'd0;
        endcase
    end

endmodule
