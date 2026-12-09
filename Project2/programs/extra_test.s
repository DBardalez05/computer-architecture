addi x1, x0, 64     # Base address in data memory
addi x2, x0, -1     # x2 = FFFFFFFF
sw   x2, 0(x1)      # Store an entire word
lw   x8, 0(x1)      # Verify the word store

addi x3, x0, 0x12
sb   x3, 1(x1)      # Replace the second byte

addi x4, x0, 0x345
sh   x4, 2(x1)      # Replace the upper two bytes

fence iorw, iorw

lw   x5, 0(x1)
lb   x6, 0(x1)
lhu  x7, 2(x1)