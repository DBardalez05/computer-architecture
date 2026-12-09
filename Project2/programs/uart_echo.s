# uart_echo.s - send back every byte received over the UART.
# First board test for the UART: every key typed in the serial terminal
# should appear again. (Needs a working rtl/uart.sv.)

.include "mmio.inc"

wait_byte:
    lw   t0, UART_STATUS(x0)
    andi t0, t0, 2              # bit 1: a byte is waiting?
    beqz t0, wait_byte
    lw   t1, UART_RX(x0)        # take the byte (this load removes it)

wait_tx:
    lw   t0, UART_STATUS(x0)
    andi t0, t0, 1              # bit 0: still sending the last byte?
    bnez t0, wait_tx
    sw   t1, UART_TX(x0)        # send it back
    j    wait_byte
