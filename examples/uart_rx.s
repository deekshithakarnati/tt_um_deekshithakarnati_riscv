# Deterministic 8N1 UART Receiver on ui_in[0], echoes received byte to uo_out[7:0]
    li   s0, 0x40000000
    sw   zero, 0(s0)
wait_idle:
    lw   t0, 12(s0)
    andi t0, t0, 1
    beq  t0, zero, wait_idle
wait_start:
    lw   t0, 12(s0)
    andi t0, t0, 1
    bne  t0, zero, wait_start
    sw   zero, 16(s0)      # reset cycle_cnt at falling edge
    li   t2, 30
    sw   t2, 20(s0)        # wait 1.5 bit periods (30 cycles) to center of bit 0
    li   a0, 0
    li   a1, 0
    li   a2, 8
rx_loop:
    lw   t0, 12(s0)
    andi t0, t0, 1
    sll  t0, t0, a1
    or   a0, a0, t0
    addi t2, t2, 20
    sw   t2, 20(s0)        # sample every 20 cycles
    addi a1, a1, 1
    bne  a1, a2, rx_loop
    sw   a0, 0(s0)         # display received byte on uo_out[7:0]
rx_done:
    j    rx_done
