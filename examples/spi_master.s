# Deterministic SPI Mode 0 (CPOL=0, CPHA=0) Master on uo_out:
# uo_out[1] = SCLK, uo_out[2] = MOSI, uo_out[3] = CS_N
    li   s0, 0x40000000    # MMIO base
    li   t0, 0x08          # CS_N=1, SCLK=0, MOSI=0
    sw   t0, 0(s0)
    sw   zero, 16(s0)      # cycle_cnt = 0
    li   t2, 10
    sw   t2, 20(s0)

    # Assert CS_N = 0
    sw   zero, 0(s0)
    addi t2, t2, 10
    sw   t2, 20(s0)

    # Shift out 0xA5 MSB-first
    li   a0, 0xA5
    li   a1, 8
spi_loop:
    srli t1, a0, 7
    andi t1, t1, 1
    slli t1, t1, 2         # MOSI on bit 2 (CS_N=0, SCLK=0)
    sw   t1, 0(s0)         # setup MOSI before rising SCLK
    addi t2, t2, 10
    sw   t2, 20(s0)

    ori  t3, t1, 0x02      # SCLK = 1 (rising edge samples MOSI)
    sw   t3, 0(s0)
    addi t2, t2, 10
    sw   t2, 20(s0)

    sw   t1, 0(s0)         # SCLK = 0
    slli a0, a0, 1
    addi a1, a1, -1
    bne  a1, zero, spi_loop

    # Deassert CS_N = 1
    sw   t0, 0(s0)
spi_done:
    j    spi_done
