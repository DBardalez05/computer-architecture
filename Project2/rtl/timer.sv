// timer.sv - a programmable timer.
//
// When enabled, COUNT goes 0, 1, 2, ..., PERIOD-1, 0, 1, ... (one step per
// clock). Every time it wraps back to 0, FLAG becomes 1. Software waits for
// FLAG, does its work, then clears FLAG. With a 12 MHz clock, PERIOD = 12000
// gives one tick every millisecond.
//
// Registers (base address 0xFFFFFF20, word access only):
//   addr 0  CTRL    R/W  bit 0 = enable (COUNT stays 0 while disabled)
//   addr 1  PERIOD  R/W  number of clocks between ticks (use 1 or more)
//   addr 2  COUNT   R    current count
//   addr 3  FLAG    R/W  bit 0 = 1 after a tick. Writing any value clears it.

module timer (
    input  logic        clk,
    input  logic        reset,
    input  logic [1:0]  addr,       // which register (0-3)
    input  logic        write,      // 1 for one clock when the CPU stores
    input  logic        read,       // 1 for one clock when the CPU loads (unused here)
    input  logic [31:0] wdata,
    output logic [31:0] rdata       // value of register "addr"
);

    localparam CTRL   = 2'd0;
    localparam PERIOD = 2'd1;
    localparam COUNT  = 2'd2;
    localparam FLAG   = 2'd3;

    logic        enable;
    logic [31:0] period;
    logic [31:0] count;
    logic        flag;

    always_ff @(posedge clk) begin
        if (reset) begin
            enable <= 1'b0;
            period <= 32'd0;
            count  <= 32'd0;
            flag   <= 1'b0;
        end
        else begin
            // 1. The CPU writes a register
            if (write && addr == CTRL)   enable <= wdata[0];
            if (write && addr == PERIOD) period <= wdata;
            if (write && addr == FLAG)   flag   <= 1'b0;

            // 2. Count. (This comes second, so if a tick and a clear happen
            //    in the same clock, the tick wins and is not lost.)
            if (!enable) begin
                count <= 32'd0;
            end
            else if (count >= period - 1) begin
                count <= 32'd0;
                flag  <= 1'b1;
            end
            else begin
                count <= count + 1;
            end
        end
    end

    always_comb begin
        case (addr)
            CTRL:    rdata = {31'd0, enable};
            PERIOD:  rdata = period;
            COUNT:   rdata = count;
            default: rdata = {31'd0, flag};     // FLAG
        endcase
    end

endmodule
