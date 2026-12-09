// memory.sv - instruction memory, data memory and the original peripherals.
//
// Shortened version of the course-provided memory.sv, same behavior.
//
//   0x00000000-0x00000FFF  data memory, 4 kB (byte, half-word and word access)
//   0x00001000-0x00001FFF  instruction memory, 4 kB (word reads only)
//   0xFFFFFFFC             LED brightness: 0xLLRRGGBB, one 8-bit PWM per LED
//   0xFFFFFFF8             milliseconds since start (read only)
//   0xFFFFFFF4             microseconds since start (read only)
// Other addresses read as 0 and ignore writes.
//
// Every word is stored as 4 separate bytes ("lanes"), so sb/sh can change
// just one or two bytes. Reads come out one clock after the address.

module memory #(
    parameter IMEM_INIT_FILE_PREFIX = "",       // program: PREFIX0.txt ... PREFIX3.txt
    parameter CLK_FREQ = 12000000
)(
    input  logic        clk,
    input  logic [2:0]  funct3,                 // 000 lb/sb, 001 lh/sh, 010 lw/sw, 100 lbu, 101 lhu
    input  logic        dmem_wren,
    input  logic [31:0] dmem_address,
    input  logic [31:0] dmem_data_in,
    input  logic [31:0] imem_address,
    output logic [31:0] imem_data_out,
    output logic [31:0] dmem_data_out,
    output logic        led,                    // PWM outputs, 1 = on
    output logic        red,
    output logic        green,
    output logic        blue
);

    // ---------------- Instruction memory ----------------
    logic [31:0] imem_word;

    for (genvar i = 0; i < 4; i++) begin : imem
        localparam FILE_END = (i == 0) ? "0.txt" : (i == 1) ? "1.txt" : (i == 2) ? "2.txt" : "3.txt";

        memory_array #(
            .INIT_FILE ((IMEM_INIT_FILE_PREFIX != "") ? {IMEM_INIT_FILE_PREFIX, FILE_END} : "")
        ) lane (
            .clk          (clk),
            .write_enable (1'b0),
            .address      (imem_address[11:2]),
            .data_in      (8'd0),
            .data_out     (imem_word[8*i +: 8])
        );
    end

    assign imem_data_out = (imem_address[31:12] == 20'd1) ? imem_word : 32'd0;

    // ---------------- Which address is it? ----------------
    logic is_dmem, is_leds, is_millis, is_micros;

    assign is_dmem   = (dmem_address[31:12] == 20'd0);
    assign is_leds   = (dmem_address[31:2] == 30'h3FFFFFFF);
    assign is_millis = (dmem_address[31:2] == 30'h3FFFFFFE);
    assign is_micros = (dmem_address[31:2] == 30'h3FFFFFFD);

    // ---------------- Stores: which bytes, and what data ----------------
    // byte_enable bit i = write byte lane i.
    // write_lanes puts the data in the right lanes: a byte goes to all
    // 4 lanes and a half-word to both halves, so whichever lane is
    // enabled already holds the right value.
    logic [3:0]  byte_enable;
    logic [31:0] write_lanes;

    always_comb begin
        if (funct3[1]) begin                                    // sw
            byte_enable = 4'b1111;
            write_lanes = dmem_data_in;
        end
        else if (funct3[0]) begin                               // sh
            byte_enable = dmem_address[1] ? 4'b1100 : 4'b0011;
            write_lanes = {2{dmem_data_in[15:0]}};
        end
        else begin                                              // sb
            byte_enable = 4'b0001 << dmem_address[1:0];
            write_lanes = {4{dmem_data_in[7:0]}};
        end
    end

    // ---------------- Data memory ----------------
    logic [31:0] dmem_word;

    for (genvar i = 0; i < 4; i++) begin : dmem
        memory_array lane (
            .clk          (clk),
            .write_enable (dmem_wren && is_dmem && byte_enable[i]),
            .address      (dmem_address[11:2]),
            .data_in      (write_lanes[8*i +: 8]),
            .data_out     (dmem_word[8*i +: 8])
        );
    end

    // ---------------- Peripherals ----------------
    logic [31:0] leds   = 32'd0;
    logic [31:0] millis = 32'd0;
    logic [31:0] micros = 32'd0;

    always_ff @(posedge clk) begin
        for (int i = 0; i < 4; i++)
            if (dmem_wren && is_leds && byte_enable[i])
                leds[8*i +: 8] <= write_lanes[8*i +: 8];
    end

    // PWM: each LED is on while the counter is below its brightness
    logic [7:0] pwm_counter = 8'd0;

    always_ff @(posedge clk)
        pwm_counter <= pwm_counter + 1;

    assign led   = (pwm_counter < leds[31:24]);
    assign red   = (pwm_counter < leds[23:16]);
    assign green = (pwm_counter < leds[15:8]);
    assign blue  = (pwm_counter < leds[7:0]);

    // Millisecond and microsecond counters
    localparam TICKS_PER_MS = CLK_FREQ / 1000;
    localparam TICKS_PER_US = CLK_FREQ / 1000000;

    logic [$clog2(TICKS_PER_MS) - 1:0] ms_ticks = '0;
    logic [$clog2(TICKS_PER_US) - 1:0] us_ticks = '0;

    always_ff @(posedge clk) begin
        if (ms_ticks == TICKS_PER_MS - 1) begin
            ms_ticks <= '0;
            millis   <= millis + 1;
        end
        else
            ms_ticks <= ms_ticks + 1;

        if (us_ticks == TICKS_PER_US - 1) begin
            us_ticks <= '0;
            micros   <= micros + 1;
        end
        else
            us_ticks <= us_ticks + 1;
    end

    // ---------------- Loads ----------------
    // Remember this clock's request, because the answer comes next clock
    logic [31:0] peripheral_word = 32'd0;
    logic        was_dmem        = 1'b0;
    logic [2:0]  load_funct3     = 3'b010;
    logic [1:0]  load_offset     = 2'd0;

    always_ff @(posedge clk) begin
        was_dmem    <= is_dmem;
        load_funct3 <= funct3;
        load_offset <= dmem_address[1:0];

        if (is_leds)
            peripheral_word <= leds;
        else if (is_millis)
            peripheral_word <= millis;
        else if (is_micros)
            peripheral_word <= micros;
        else
            peripheral_word <= 32'd0;
    end

    // Pick the byte or half-word out of the word, then extend it to 32 bits
    logic [31:0] word;
    logic [15:0] half;
    logic [7:0]  byte_value;

    assign word       = was_dmem ? dmem_word : peripheral_word;
    assign half       = load_offset[1] ? word[31:16] : word[15:0];
    assign byte_value = word[8*load_offset +: 8];

    always_comb begin
        if (load_funct3[1])                                     // lw
            dmem_data_out = word;
        else if (load_funct3[0])                                // lh, lhu
            dmem_data_out = load_funct3[2] ? {16'd0, half} : {{16{half[15]}}, half};
        else                                                    // lb, lbu
            dmem_data_out = load_funct3[2] ? {24'd0, byte_value} : {{24{byte_value[7]}}, byte_value};
    end

endmodule


// One byte lane: 1024 bytes. Becomes FPGA block RAM.
module memory_array #(
    parameter INIT_FILE = ""
)(
    input  logic       clk,
    input  logic       write_enable,
    input  logic [9:0] address,
    input  logic [7:0] data_in,
    output logic [7:0] data_out
);

    logic [7:0] memory [0:1023];

    initial begin
        if (INIT_FILE != "")
            $readmemh(INIT_FILE, memory);
        else
            for (int i = 0; i < 1024; i++)
                memory[i] = 8'd0;
    end

    always_ff @(posedge clk) begin
        if (write_enable)
            memory[address] <= data_in;
        else
            data_out <= memory[address];
    end

endmodule
