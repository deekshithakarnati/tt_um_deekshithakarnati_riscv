# Dallas 1-Wire Open-Drain Master on uio[2] (Reset pulse + Skip ROM 0xCC)
    li   s0, 0x40000000
    sw   zero, 4(s0)       # uio_out = 0x00 (strict open-drain)
    sw   zero, 8(s0)       # uio_oe  = 0x00 (idle high via pull-up)
    sw   zero, 16(s0)
    li   t2, 10
    sw   t2, 20(s0)

    # 1-Wire Reset Pulse (40 cycles low, 40 cycles high)
    li   t0, 0x04
    sw   t0, 8(s0)
    addi t2, t2, 40
    sw   t2, 20(s0)
    sw   zero, 8(s0)
    addi t2, t2, 40
    sw   t2, 20(s0)

    # Shift out 0xCC LSB-first (bit=1: 4 cycles low + 16 high; bit=0: 16 low + 4 high)
    li   a0, 0xCC
    li   a1, 8
ow_loop:
    sw   t0, 8(s0)         # pull uio[2] low to start slot
    andi t1, a0, 1
    beq  t1, zero, ow_zero
    addi t2, t2, 4
    sw   t2, 20(s0)
    sw   zero, 8(s0)       # release early for '1'
    addi t2, t2, 16
    sw   t2, 20(s0)
    j    ow_next
ow_zero:
    addi t2, t2, 16
    sw   t2, 20(s0)
    sw   zero, 8(s0)       # release late for '0'
    addi t2, t2, 4
    sw   t2, 20(s0)
ow_next:
    srli a0, a0, 1
    addi a1, a1, -1
    bne  a1, zero, ow_loop
ow_done:
    j    ow_done
