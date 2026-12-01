# True Open-Drain I2C Master on uio[0] (SCL) and uio[1] (SDA)
# uio_out = 0x00 always; uio_oe=1 pulls LOW, uio_oe=0 releases to pull-up HIGH
    li   s0, 0x40000000
    sw   zero, 4(s0)       # uio_out = 0x00 (strict open-drain)
    sw   zero, 8(s0)       # uio_oe  = 0x00 (SCL=1, SDA=1 idle)
    sw   zero, 16(s0)      # cycle_cnt = 0
    li   t2, 10
    sw   t2, 20(s0)

    # I2C START: pull SDA low (oe=0x02) while SCL stays high
    li   t0, 0x02
    sw   t0, 8(s0)
    addi t2, t2, 10
    sw   t2, 20(s0)

    # Pull SCL low too (oe=0x03)
    li   t0, 0x03
    sw   t0, 8(s0)
    addi t2, t2, 10
    sw   t2, 20(s0)

    # Shift out 8 bits (0x42 = addr 0x21 + W=0) MSB-first
    li   a0, 0x42
    li   a1, 8
i2c_loop:
    srli t1, a0, 7
    andi t1, t1, 1         # data bit (1=release SDA, 0=pull SDA low)
    xori t1, t1, 1         # invert for open-drain OE
    slli t1, t1, 1         # SDA OE on bit 1
    ori  t3, t1, 0x01      # SCL OE=1 (SCL low)
    sw   t3, 8(s0)         # setup SDA while SCL low
    addi t2, t2, 10
    sw   t2, 20(s0)

    sw   t1, 8(s0)         # release SCL (SCL=1 rising edge)
    addi t2, t2, 10
    sw   t2, 20(s0)

    sw   t3, 8(s0)         # pull SCL low again
    slli a0, a0, 1
    addi a1, a1, -1
    bne  a1, zero, i2c_loop

    # 9th clock for ACK (release SDA)
    li   t0, 0x01
    sw   t0, 8(s0)
    addi t2, t2, 10
    sw   t2, 20(s0)
    sw   zero, 8(s0)       # SCL high
    addi t2, t2, 10
    sw   t2, 20(s0)

    # I2C STOP: pull SCL+SDA low, release SCL, then release SDA
    li   t0, 0x03
    sw   t0, 8(s0)
    addi t2, t2, 10
    sw   t2, 20(s0)
    li   t0, 0x02          # SCL=1, SDA=0
    sw   t0, 8(s0)
    addi t2, t2, 10
    sw   t2, 20(s0)
    sw   zero, 8(s0)       # SCL=1, SDA=1 (STOP)
i2c_done:
    j    i2c_done
