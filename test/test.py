import pathlib, sys
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, RisingEdge

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent.parent / "tools"))
from asm import assemble_text

async def boot_and_load(dut, asm_relpath):
    asm_path = pathlib.Path(__file__).resolve().parent.parent / asm_relpath
    words = assemble_text(asm_path.read_text())

    clock = Clock(dut.clk, 20, unit="ns")
    cocotb.start_soon(clock.start())

    dut.ena.value = 1
    dut.ui_in.value = 0
    dut.uio_in.value = 0x80  # prog_mode = 1
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 4)
    dut.rst_n.value = 1
    await ClockCycles(dut.clk, 2)

    for w in words:
        for byte_idx in range(4):
            dut.ui_in.value = (w >> (8 * byte_idx)) & 0xFF
            dut.uio_in.value = 0xC0  # prog_mode=1, prog_stb=1
            await ClockCycles(dut.clk, 3)
            dut.uio_in.value = 0x80  # prog_mode=1, prog_stb=0
            await ClockCycles(dut.clk, 3)

    dut.ui_in.value = 0
    dut.uio_in.value = 0x00  # Enter Run Mode (PC = 0)

@cocotb.test()
async def test_uart_tx(dut):
    await boot_and_load(dut, "examples/uart_tx.s")
    # Wait for idle high then falling start edge on uo_out[0]
    while int(dut.uo_out.value) & 1 == 0:
        await ClockCycles(dut.clk, 1)
    while int(dut.uo_out.value) & 1 == 1:
        await ClockCycles(dut.clk, 1)
    # Sample at mid-start bit (+10 cycles) and every 20 cycles thereafter
    await ClockCycles(dut.clk, 10)
    assert (int(dut.uo_out.value) & 1) == 0, "Expected UART start bit 0"
    rx_byte = 0
    for i in range(8):
        await ClockCycles(dut.clk, 20)
        bit = int(dut.uo_out.value) & 1
        rx_byte |= (bit << i)
    await ClockCycles(dut.clk, 20)
    assert (int(dut.uo_out.value) & 1) == 1, "Expected UART stop bit 1"
    assert rx_byte == 0x55, f"UART mismatch: expected 0x55, got 0x{rx_byte:02x}"

@cocotb.test()
async def test_spi_master(dut):
    await boot_and_load(dut, "examples/spi_master.s")
    # Wait for CS_N (uo_out[3]) to go low
    while (int(dut.uo_out.value) >> 3) & 1 == 1:
        await ClockCycles(dut.clk, 1)
    rx_byte = 0
    prev_sclk = 0
    bits_seen = 0
    while bits_seen < 8:
        await ClockCycles(dut.clk, 1)
        val = int(dut.uo_out.value)
        sclk = (val >> 1) & 1
        mosi = (val >> 2) & 1
        if prev_sclk == 0 and sclk == 1:
            rx_byte = (rx_byte << 1) | mosi
            bits_seen += 1
        prev_sclk = sclk
    assert rx_byte == 0xA5, f"SPI mismatch: expected 0xA5, got 0x{rx_byte:02x}"

@cocotb.test()
async def test_i2c_open_drain(dut):
    await boot_and_load(dut, "examples/i2c_write.s")
    # Wait for START: SCL released (uio_oe[0]==0) and SDA pulled low (uio_oe[1]==1)
    while True:
        await ClockCycles(dut.clk, 1)
        oe = int(dut.uio_oe.value)
        assert int(dut.uio_out.value) == 0, "I2C must never drive push-pull high"
        if (oe & 0x03) == 0x02:
            break
    rx_byte = 0
    prev_scl = 1
    bits_seen = 0
    while bits_seen < 8:
        await ClockCycles(dut.clk, 1)
        oe = int(dut.uio_oe.value)
        scl = 0 if (oe & 0x01) else 1
        sda = 0 if (oe & 0x02) else 1
        if prev_scl == 0 and scl == 1:
            rx_byte = (rx_byte << 1) | sda
            bits_seen += 1
        prev_scl = scl
    assert rx_byte == 0x42, f"I2C mismatch: expected 0x42, got 0x{rx_byte:02x}"
