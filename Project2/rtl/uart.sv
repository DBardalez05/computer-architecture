// UART communication between the FPGA and computer.
// 12 MHz clock, 115200 baud, 8 data bits,
// no parity and one stop bit.

module uart (
    input  logic        clk,
    input  logic        reset,
    input  logic [1:0]  addr,
    input  logic        write,
    input  logic        read,
    input  logic [31:0] wdata,
    output logic [31:0] rdata,

    input  logic        rx,
    output logic        tx
);

    localparam CLKS_PER_BIT = 104;

    // Transmitter signals
    typedef enum logic [1:0] {
        TX_IDLE,
        TX_START,
        TX_DATA,
        TX_STOP
    } tx_state_t;

    tx_state_t tx_state;

    logic [6:0] tx_count;
    logic [2:0] tx_bit;
    logic [7:0] tx_data;
    logic tx_busy;

    // Receiver signals
    typedef enum logic [1:0] {
        RX_IDLE,
        RX_START,
        RX_DATA,
        RX_STOP
    } rx_state_t;

    rx_state_t rx_state;

    logic [6:0] rx_count;
    logic [2:0] rx_bit;
    logic [7:0] rx_shift;
    logic [7:0] rx_data;

    logic rx_ready;
    logic rx_lost;

    logic rx_sync1;
    logic rx_sync2;

    // Synchronize incoming RX signal
    always_ff @(posedge clk) begin
        if (reset) begin
            rx_sync1 <= 1'b1;
            rx_sync2 <= 1'b1;
        end
        else begin
            rx_sync1 <= rx;
            rx_sync2 <= rx_sync1;
        end
    end

    // Transmitter output
    always_comb begin
        case (tx_state)
            TX_START: tx = 1'b0;
            TX_DATA:  tx = tx_data[tx_bit];
            default:  tx = 1'b1;
        endcase
    end

    assign tx_busy = (tx_state != TX_IDLE);

    // Transmitter FSM
    always_ff @(posedge clk) begin
        if (reset) begin
            tx_state <= TX_IDLE;
            tx_count <= 0;
            tx_bit   <= 0;
            tx_data  <= 0;
        end
        else begin
            case (tx_state)

                TX_IDLE: begin
                    tx_count <= 0;
                    tx_bit <= 0;

                    if (write && addr == 2'd0) begin
                        tx_data <= wdata[7:0];
                        tx_state <= TX_START;
                    end
                end

                TX_START: begin
                    if (tx_count == CLKS_PER_BIT - 1) begin
                        tx_count <= 0;
                        tx_state <= TX_DATA;
                    end
                    else begin
                        tx_count <= tx_count + 1;
                    end
                end

                TX_DATA: begin
                    if (tx_count == CLKS_PER_BIT - 1) begin
                        tx_count <= 0;

                        if (tx_bit == 3'd7) begin
                            tx_state <= TX_STOP;
                        end
                        else begin
                            tx_bit <= tx_bit + 1;
                        end
                    end
                    else begin
                        tx_count <= tx_count + 1;
                    end
                end

                TX_STOP: begin
                    if (tx_count == CLKS_PER_BIT - 1) begin
                        tx_count <= 0;
                        tx_state <= TX_IDLE;
                    end
                    else begin
                        tx_count <= tx_count + 1;
                    end
                end

                default: tx_state <= TX_IDLE;

            endcase
        end
    end

    // Receiver FSM
    always_ff @(posedge clk) begin
        if (reset) begin
            rx_state <= RX_IDLE;
            rx_count <= 0;
            rx_bit   <= 0;
            rx_shift <= 0;
            rx_data  <= 0;
            rx_ready <= 1'b0;
            rx_lost  <= 1'b0;
        end
        else begin

            // Reading the received byte frees the buffer
            if (read && addr == 2'd1) begin
                rx_ready <= 1'b0;
            end

            case (rx_state)

                RX_IDLE: begin
                    rx_count <= 0;
                    rx_bit <= 0;

                    if (rx_sync2 == 1'b0) begin
                        rx_state <= RX_START;
                    end
                end

                // Check the middle of the start bit
                RX_START: begin
                    if (rx_count == (CLKS_PER_BIT / 2) - 1) begin
                        rx_count <= 0;

                        if (rx_sync2 == 1'b0) begin
                            rx_state <= RX_DATA;
                        end
                        else begin
                            rx_state <= RX_IDLE;
                        end
                    end
                    else begin
                        rx_count <= rx_count + 1;
                    end
                end

                // Receive the eight data bits
                RX_DATA: begin
                    if (rx_count == CLKS_PER_BIT - 1) begin
                        rx_count <= 0;
                        rx_shift[rx_bit] <= rx_sync2;

                        if (rx_bit == 3'd7) begin
                            rx_state <= RX_STOP;
                        end
                        else begin
                            rx_bit <= rx_bit + 1;
                        end
                    end
                    else begin
                        rx_count <= rx_count + 1;
                    end
                end

                // Check stop bit and store received byte
                RX_STOP: begin
                    if (rx_count == CLKS_PER_BIT - 1) begin
                        rx_count <= 0;
                        rx_state <= RX_IDLE;

                        if (rx_sync2 == 1'b1) begin
                            if (!rx_ready || (read && addr == 2'd1)) begin
                                rx_data <= rx_shift;
                                rx_ready <= 1'b1;
                            end
                            else begin
                                rx_lost <= 1'b1;
                            end
                        end
                    end
                    else begin
                        rx_count <= rx_count + 1;
                    end
                end

                default: rx_state <= RX_IDLE;

            endcase
        end
    end

    // Memory-mapped UART registers
    always_comb begin
        case (addr)
            2'd1: rdata = rx_ready ? {24'd0, rx_data} : 32'd0;
            2'd2: rdata = {29'd0, rx_lost, rx_ready, tx_busy};
            default: rdata = 32'd0;
        endcase
    end

endmodule