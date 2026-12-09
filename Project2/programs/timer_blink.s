# timer_blink.s - blink the onboard red LED twice per second using the timer.
#
# The timer ticks every 250 ms. After each tick we toggle the LED.

.include "mmio.inc"

main:
    li   t0, 3000000            # 250 ms = 3,000,000 clocks at 12 MHz
    sw   t0, TIMER_PERIOD(x0)
    li   t0, 1
    sw   t0, TIMER_CTRL(x0)     # start the timer

    li   s0, 0x00FF0000         # red channel of the LEDS register
    li   s1, 0                  # current LED value (starts off)

wait_tick:
    lw   t0, TIMER_FLAG(x0)
    beqz t0, wait_tick          # no tick yet: keep waiting
    sw   x0, TIMER_FLAG(x0)     # clear the flag for the next tick

    xor  s1, s1, s0             # toggle red
    sw   s1, LEDS(x0)
    j    wait_tick
