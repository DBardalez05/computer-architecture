# matrix_demo.s - a dot runs across the 8x8 LED matrix.
#
#   - The timer moves the dot to the next pixel every 100 ms.
#   - Each press of button SW changes its color: red -> green -> blue -> red.
#   - The onboard RGB LED shows the same color.
#
# Registers used:
#   s0 = pixel number of the dot (0-63)
#   s1 = color of the dot (0x00RRGGBB)
#   s2 = button value the last time we looked (to notice a new press)

.include "mmio.inc"

.equ RED, 0x00200000            # dim colors: 64 LEDs at full power is too much for USB

main:
    li   t0, 1200000            # 100 ms = 1,200,000 clocks at 12 MHz
    sw   t0, TIMER_PERIOD(x0)
    li   t0, 1
    sw   t0, TIMER_CTRL(x0)     # start the timer

    li   s0, 0
    li   s1, RED
    li   s2, 0
    sw   s1, MATRIX(x0)         # draw the dot at pixel 0
    sw   s1, LEDS(x0)

loop:
    # ---- 1. New button press? Then change color. ----
    lw   t0, GPIO_IN(x0)
    andi t0, t0, 1
    beq  t0, s2, check_timer    # button did not change
    mv   s2, t0
    beqz t0, check_timer        # it changed to "released": nothing to do

    srli s1, s1, 8              # red -> green -> blue (move the byte down)
    bnez s1, show_color
    li   s1, RED                # after blue comes red again
show_color:
    sw   s1, LEDS(x0)

    # ---- 2. Time to move the dot? ----
check_timer:
    lw   t0, TIMER_FLAG(x0)
    beqz t0, loop
    sw   x0, TIMER_FLAG(x0)

    slli t1, s0, 2              # byte offset of pixel s0 = 4 * s0
    sw   x0, MATRIX(t1)         # erase the dot

    addi s0, s0, 1
    andi s0, s0, 63             # after pixel 63 comes pixel 0

    slli t1, s0, 2
    sw   s1, MATRIX(t1)         # draw the dot in its new place
    j    loop
