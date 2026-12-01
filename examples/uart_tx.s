# Deterministic 8N1 UART Transmitter on uo_out[0]
# Transmits byte 0x55 with exact 20-cycle bit spacing using hardware WAIT_UNTIL
    li   s0, 0x40000000    # MMIO base
    li   t0, 1
    sw   t0, 0(s0)         # uo_out[0] = 1 (UART idle high)
    sw   zero, 16(s0)      # cycle_cnt = 0
    li   t2, 20            # target timestamp = 20
    sw   t2, 20(s0)        # wait until cycle 20

    # Start bit (0)
    sw   zero, 0(s0)       # uo_out[0] = 0
    addi t2, t2, 20
    sw   t2, 20(s0)        # hold start bit for 20 cycles

    # Shift out 8 data bits (0x55, LSB first)
    li   a0, 0x55
    li   a1, 8
uart_loop:
    andi t1, a0, 1
    sw   t1, 0(s0)         # drive TX bit
    srli a0, a0, 1
    addi t2, t2, 20
    sw   t2, 20(s0)        # exact 20-cycle bit period
    addi a1, a1, -1
    bne  a1, zero, uart_loop

    # Stop bit (1)
    sw   t0, 0(s0)         # uo_out[0] = 1
    addi t2, t2, 20
    sw   t2, 20(s0)
done:
    j    done
