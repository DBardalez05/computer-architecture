# io_test.s - touches every Project 2 peripheral once, then halts.
# sim/tb_io.sv runs it and checks the registers written below.
# (The testbench holds the button down the whole time.)

.include "mmio.inc"

    # ---- GPIO ----
    li   t0, 0xA5
    sw   t0, GPIO_OUT(x0)
    lw   a0, GPIO_OUT(x0)       # a0 = 0xA5      (read back)
    lw   a1, GPIO_IN(x0)        # a1 = 1         (button pressed)

    # ---- Timer: one tick every 50 clocks ----
    li   t0, 50
    sw   t0, TIMER_PERIOD(x0)
    lw   a2, TIMER_PERIOD(x0)   # a2 = 50
    li   t0, 1
    sw   t0, TIMER_CTRL(x0)
    lw   a3, TIMER_FLAG(x0)     # a3 = 0         (no tick yet)
wait_tick:
    lw   t0, TIMER_FLAG(x0)
    beqz t0, wait_tick
    sw   x0, TIMER_FLAG(x0)
    lw   a4, TIMER_FLAG(x0)     # a4 = 0         (flag was cleared)
    lw   a5, TIMER_COUNT(x0)    # a5 < 50        (timer keeps counting)

    # ---- LED matrix: pixel 5 ----
    li   t0, 0x123456
    li   t1, 20                 # pixel 5 is at byte offset 4 * 5 = 20
    sw   t0, MATRIX(t1)

    # ---- The old memory and peripherals still work ----
    li   t0, 0x55
    sw   t0, 16(x0)
    lw   a6, 16(x0)             # a6 = 0x55      (data memory)
    li   t0, 0x01020304
    sw   t0, LEDS(x0)
    lw   a7, LEDS(x0)           # a7 = 0x01020304 (onboard LED register)

    .word 0                     # invalid instruction: the CPU halts
