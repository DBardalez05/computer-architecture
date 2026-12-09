# mmio.inc - peripheral addresses. Use with:  .include "mmio.inc"
#
# Every address is a small negative number, so it can be used directly as the
# offset from x0:   sw t0, TIMER_CTRL(x0)   (no lui needed)

# Provided by memory.sv
.equ LEDS,          -4      # 0xFFFFFFFC  onboard LED brightness 0xLLRRGGBB
.equ MILLIS,        -8      # 0xFFFFFFF8  milliseconds since start (read only)
.equ MICROS,        -12     # 0xFFFFFFF4  microseconds since start (read only)

# Timer (timer.sv)
.equ TIMER_CTRL,    -224    # 0xFFFFFF20  bit 0 = enable
.equ TIMER_PERIOD,  -220    # 0xFFFFFF24  clocks between ticks
.equ TIMER_COUNT,   -216    # 0xFFFFFF28  current count (read only)
.equ TIMER_FLAG,    -212    # 0xFFFFFF2C  1 after a tick, write to clear

# UART (uart.sv)
.equ UART_TX,       -240    # 0xFFFFFF10  write a byte to send it
.equ UART_RX,       -236    # 0xFFFFFF14  read the received byte
.equ UART_STATUS,   -232    # 0xFFFFFF18  bit 0 TX busy, bit 1 RX ready, bit 2 RX lost

# GPIO (gpio.sv)
.equ GPIO_OUT,      -256    # 0xFFFFFF00  bits 7-0 drive the header pins
.equ GPIO_IN,       -252    # 0xFFFFFF04  bit 0 = button SW (1 = pressed)

# LED matrix (led_matrix.sv): pixel i is at MATRIX + 4*i, color 0x00RRGGBB
# Pixels go row by row: i = 8 * row + column
.equ MATRIX,        -512    # 0xFFFFFE00

# Clock
.equ CLOCKS_PER_MS, 12000   # 12 MHz
