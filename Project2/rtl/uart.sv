// uart.sv - serial port to the computer.   *** PLACEHOLDER - David's part ***
//
// soc.sv already connects this module, and top.sv already connects the pins.
// Only the inside of this module needs to be written. Keep the ports as they
// are and follow the same rules as timer.sv and gpio.sv.
//
// Settings: 115200 baud, 8 data bits, no parity, 1 stop bit (8N1).
//   Clocks per bit = 12,000,000 / 115,200 = 104 (0.16% error, fine).
//
// Registers (base address 0xFFFFFF10, word access only):
//   addr 0  TX_DATA  W  writing sends wdata[7:0]
//                       (software must first wait until TX_BUSY = 0)
//   addr 1  RX_DATA  R  oldest received byte in bits 7-0.
//                       A load removes it: do that when read == 1.
//   addr 2  STATUS   R  bit 0 TX_BUSY   1 = still sending the last byte
//                       bit 1 RX_READY  1 = RX_DATA holds a byte
//                       bit 2 RX_LOST   1 = a byte arrived while full
//
// Timing rules (same for every peripheral):
//   - write and read are each 1 for exactly one clock per sw / lw.
//   - rdata is just "the value of register addr", no clock needed;
//     soc.sv takes care of the one-clock delay the CPU expects.
//
// Pins: uart_rx comes from the USB-UART module's TXD, uart_tx goes to its RXD.
// rx changes at any time, so pass it through two flip-flops first (see gpio.sv).
//
// Until this is written: writes do nothing, STATUS reads 0 (never busy, no
// data), and the TX pin stays at its idle level (1).

module uart (
    input  logic        clk,
    input  logic        reset,
    input  logic [1:0]  addr,
    input  logic        write,
    input  logic        read,
    input  logic [31:0] wdata,
    output logic [31:0] rdata,

    input  logic        rx,         // serial in  (from the computer)
    output logic        tx          // serial out (to the computer)
);

    assign rdata = 32'd0;
    assign tx    = 1'b1;

endmodule
