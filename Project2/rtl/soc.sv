// soc.sv - the whole microcontroller: CPU + memory + peripherals.
//
// Memory map (all peripherals are reachable with "sw rs2, offset(x0)"
// because their addresses fit in a 12-bit negative offset):
//
//   0x00000000 - 0x00000FFF  data memory              (memory.sv)
//   0x00001000 - 0x00001FFF  instruction memory       (memory.sv)
//   0xFFFFFE00 - 0xFFFFFEFF  LED matrix, 64 pixels    (led_matrix.sv)
//   0xFFFFFF00 - 0xFFFFFF0F  GPIO                     (gpio.sv)
//   0xFFFFFF10 - 0xFFFFFF1F  UART                     (uart.sv)
//   0xFFFFFF20 - 0xFFFFFF2F  timer                    (timer.sv)
//   0xFFFFFFF4               micros                   (memory.sv)
//   0xFFFFFFF8               millis                   (memory.sv)
//   0xFFFFFFFC               onboard LED PWM          (memory.sv)
//
// memory.sv ignores stores to addresses it does not know and reads them as
// 0, so the CPU bus can go to memory.sv and the new peripherals at the same
// time; we only have to choose whose answer the CPU gets on a load.
// The new peripherals support word access only (lw / sw).

module soc #(
    parameter PROGRAM  = "",            // hex files: PROGRAM0.txt ... PROGRAM3.txt
    parameter CLK_FREQ = 12000000
)(
    input  logic       clk,
    input  logic       reset,

    // Onboard LEDs (1 = on; top.sv inverts them for the board)
    output logic       led,
    output logic       red,
    output logic       green,
    output logic       blue,

    // GPIO
    input  logic       button,          // 1 = pressed
    output logic [7:0] gpio_out,

    // UART
    input  logic       uart_rx,
    output logic       uart_tx,

    // LED matrix data line
    output logic       matrix_data
);

    // ---------------- CPU ----------------
    logic [31:0] imem_address;
    logic [31:0] imem_data_out;
    logic [31:0] dmem_address;
    logic [31:0] dmem_data_in;
    logic        dmem_wren;
    logic        dmem_rden;
    logic [2:0]  funct3;
    logic [31:0] dmem_data_out;         // what the CPU receives on a load

    core cpu (
        .clk           (clk),
        .reset         (reset),
        .imem_address  (imem_address),
        .imem_data_out (imem_data_out),
        .dmem_address  (dmem_address),
        .dmem_data_in  (dmem_data_in),
        .dmem_wren     (dmem_wren),
        .dmem_rden     (dmem_rden),
        .funct3        (funct3),
        .dmem_data_out (dmem_data_out)
    );

    // ---------------- Memory (provided, unchanged) ----------------
    logic [31:0] mem_data_out;

    memory #(
        .IMEM_INIT_FILE_PREFIX (PROGRAM),
        .CLK_FREQ              (CLK_FREQ)
    ) mem (
        .clk           (clk),
        .funct3        (funct3),
        .dmem_wren     (dmem_wren),
        .dmem_address  (dmem_address),
        .dmem_data_in  (dmem_data_in),
        .imem_address  (imem_address),
        .imem_data_out (imem_data_out),
        .dmem_data_out (mem_data_out),
        .reset         (),              // not used
        .led           (led),
        .red           (red),
        .green         (green),
        .blue          (blue)
    );

    // ---------------- Address decoding ----------------
    logic is_matrix;
    logic is_gpio;
    logic is_uart;
    logic is_timer;

    assign is_matrix = (dmem_address[31:8] == 24'hFFFFFE);     // FFFFFE00-FFFFFEFF
    assign is_gpio   = (dmem_address[31:4] == 28'hFFFFFF0);    // FFFFFF00-FFFFFF0F
    assign is_uart   = (dmem_address[31:4] == 28'hFFFFFF1);    // FFFFFF10-FFFFFF1F
    assign is_timer  = (dmem_address[31:4] == 28'hFFFFFF2);    // FFFFFF20-FFFFFF2F

    // ---------------- Peripherals ----------------
    // Every peripheral gets the same signals:
    //   addr  - register number inside the peripheral (address bits 3:2)
    //   write - 1 for one clock when the CPU stores to this peripheral
    //   read  - 1 for one clock when the CPU loads from this peripheral
    //   rdata - the value of register addr
    logic [31:0] gpio_rdata;
    logic [31:0] uart_rdata;
    logic [31:0] timer_rdata;

    gpio gpio_module (
        .clk      (clk),
        .reset    (reset),
        .addr     (dmem_address[3:2]),
        .write    (dmem_wren && is_gpio),
        .read     (dmem_rden && is_gpio),
        .wdata    (dmem_data_in),
        .rdata    (gpio_rdata),
        .button   (button),
        .pins_out (gpio_out)
    );

    uart uart_module (
        .clk   (clk),
        .reset (reset),
        .addr  (dmem_address[3:2]),
        .write (dmem_wren && is_uart),
        .read  (dmem_rden && is_uart),
        .wdata (dmem_data_in),
        .rdata (uart_rdata),
        .rx    (uart_rx),
        .tx    (uart_tx)
    );

    timer timer_module (
        .clk   (clk),
        .reset (reset),
        .addr  (dmem_address[3:2]),
        .write (dmem_wren && is_timer),
        .read  (dmem_rden && is_timer),
        .wdata (dmem_data_in),
        .rdata (timer_rdata)
    );

    led_matrix matrix_module (
        .clk      (clk),
        .addr     (dmem_address[7:2]),  // pixel number 0-63
        .write    (dmem_wren && is_matrix),
        .wdata    (dmem_data_in),
        .data_out (matrix_data)
    );

    // ---------------- Load data back to the CPU ----------------
    // memory.sv answers a load one clock late. We delay the peripherals'
    // answer by one clock too, so the CPU sees the same timing for both.
    logic [31:0] io_rdata;
    logic [31:0] io_rdata_delayed = 32'd0;
    logic        io_selected_delayed = 1'b0;

    always_comb begin
        if (is_gpio)
            io_rdata = gpio_rdata;
        else if (is_uart)
            io_rdata = uart_rdata;
        else if (is_timer)
            io_rdata = timer_rdata;
        else
            io_rdata = 32'd0;
    end

    always_ff @(posedge clk) begin
        io_rdata_delayed    <= io_rdata;
        io_selected_delayed <= is_gpio || is_uart || is_timer;
    end

    assign dmem_data_out = io_selected_delayed ? io_rdata_delayed : mem_data_out;

endmodule
