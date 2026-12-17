# UART loopback test
# Connect TX to RX using a jumper wire

.include "mmio.inc"

# Wait for button press
wait_press:
    lw   t0, GPIO_IN(x0)
    andi t0, t0, 1
    beqz t0, wait_press

    # Blue LED
    li   t0, 0x000000FF
    sw   t0, LEDS(x0)

# Wait for button release
wait_release:
    lw   t0, GPIO_IN(x0)
    andi t0, t0, 1
    bnez t0, wait_release

    # Four bytes to test
    li   s0, 0xFFA60041
    li   s1, 4

# Get the lowest byte
next_byte:
    andi s2, s0, 255

# Wait until TX is available
wait_tx:
    lw   t0, UART_STATUS(x0)
    andi t0, t0, 1
    bnez t0, wait_tx

    sw   s2, UART_TX(x0)

    # Timeout counter
    li   t2, 500

# Wait for received data
wait_rx:
    lw   t0, UART_STATUS(x0)

    # Check for lost data
    andi t1, t0, 4
    bnez t1, fail

    # Check if RX is ready
    andi t1, t0, 2
    bnez t1, compare

    addi t2, t2, -1
    bnez t2, wait_rx

    j    fail

# Compare received and transmitted bytes
compare:
    lw   t1, UART_RX(x0)
    bne  t1, s2, fail

    srli s0, s0, 8
    addi s1, s1, -1
    bnez s1, next_byte

    # Green LED if all tests pass
    li   t0, 0x0000FF00
    sw   t0, LEDS(x0)

    j    wait_press

# Red LED if a test fails
fail:
    li   t0, 0x00FF0000
    sw   t0, LEDS(x0)

    j    wait_press