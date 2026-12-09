# button.s - while button SW is held: onboard LED green and all GPIO pins high.
#            When it is released: LED off and GPIO pins low.

.include "mmio.inc"

main:
    li   s0, 0x0000FF00         # green channel of the LEDS register
    li   s1, 0xFF               # all 8 GPIO pins

loop:
    lw   t0, GPIO_IN(x0)
    andi t0, t0, 1              # bit 0 = button
    beqz t0, released

pressed:
    sw   s0, LEDS(x0)
    sw   s1, GPIO_OUT(x0)
    j    loop

released:
    sw   x0, LEDS(x0)
    sw   x0, GPIO_OUT(x0)
    j    loop
