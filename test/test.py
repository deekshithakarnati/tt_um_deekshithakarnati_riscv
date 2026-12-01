import pathlib, sys
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent.parent / "tools"))
from asm import assemble_text

async def boot_and_load(dut, asm_relpath, idle_ui=0):
    asm_path = pathlib.Path(__file__).resolve().parent.parent / asm_relpath
    words = assemble_text(asm_path.read_text())

    clock = Clock(dut.clk, 20, unit="ns")
    cocotb.start_soon(clock.start())

    dut.ena.value = 1
    dut.ui_in.value = idle_ui
    dut.uio_in.value = 0x80
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 4)
    dut.rst_n.value = 1
    await ClockCycles(dut.clk, 2)

    for w in words:
        for byte_idx in range(4):
            dut.ui_in.value = (w >> (8 * byte_idx)) & 0xFF
            dut.uio_in.value = 0xC0
            await ClockCycles(dut.clk, 3)
            dut.uio_in.value = 0x80
            await ClockCycles(dut.clk, 3)

    dut.ui_in.value = idle_ui
    dut.uio_in.value = 0x00

@cocotb.test()
async def test_uart_tx(dut):
    await boot_and_load(dut, "examples/uart_tx.s")
    while int(dut.uo_out.value) & 1 == 0:
        await ClockCycles(dut.clk, 1)
    while int(dut.uo_out.value) & 1 == 1:
        await ClockCycles(dut.clk, 1)
    await ClockCycles(dut.clk, 10)
    assert (int(dut.uo_out.value) & 1) == 0
    rx_byte = 0
    for i in range(8):
        await ClockCycles(dut.clk, 20)
        rx_byte |= ((int(dut.uo_out.value) & 1) << i)
    await ClockCycles(dut.clk, 20)
    assert (int(dut.uo_out.value) & 1) == 1
    assert rx_byte == 0x55

@cocotb.test()
async def test_uart_rx(dut):
    await boot_and_load(dut, "examples/uart_rx.s", idle_ui=1)
    await ClockCycles(dut.clk, 15)
    dut.ui_in.value = 0  # Start bit
    await ClockCycles(dut.clk, 20)
    tx_byte = 0x3C
    for i in range(8):
        dut.ui_in.value = (tx_byte >> i) & 1
        await ClockCycles(dut.clk, 20)
    dut.ui_in.value = 1  # Stop bit
    await ClockCycles(dut.clk, 25)
    assert int(dut.uo_out.value) == 0x3C

@cocotb.test()
async def test_spi_master(dut):
    await boot_and_load(dut, "examples/spi_master.s")
    while (int(dut.uo_out.value) >> 3) & 1 == 1:
        await ClockCycles(dut.clk, 1)
    rx_byte, prev_sclk, bits_seen = 0, 0, 0
    while bits_seen < 8:
        await ClockCycles(dut.clk, 1)
        val = int(dut.uo_out.value)
        sclk, mosi = (val >> 1) & 1, (val >> 2) & 1
        if prev_sclk == 0 and sclk == 1:
            rx_byte = (rx_byte << 1) | mosi
            bits_seen += 1
        prev_sclk = sclk
    assert rx_byte == 0xA5

@cocotb.test()
async def test_i2c_open_drain(dut):
    await boot_and_load(dut, "examples/i2c_write.s")
    while True:
        await ClockCycles(dut.clk, 1)
        oe = int(dut.uio_oe.value)
        assert int(dut.uio_out.value) == 0
        if (oe & 0x03) == 0x02:
            break
    rx_byte, prev_scl, bits_seen = 0, 1, 0
    while bits_seen < 8:
        await ClockCycles(dut.clk, 1)
        oe = int(dut.uio_oe.value)
        scl = 0 if (oe & 0x01) else 1
        sda = 0 if (oe & 0x02) else 1
        if prev_scl == 0 and scl == 1:
            rx_byte = (rx_byte << 1) | sda
            bits_seen += 1
        prev_scl = scl
    assert rx_byte == 0x42

@cocotb.test()
async def test_onewire(dut):
    await boot_and_load(dut, "examples/onewire.s")
    while (int(dut.uio_oe.value) & 0x04) == 0:
        await ClockCycles(dut.clk, 1)
    while (int(dut.uio_oe.value) & 0x04) != 0:
        await ClockCycles(dut.clk, 1)
    rx_byte = 0
    for i in range(8):
        while (int(dut.uio_oe.value) & 0x04) == 0:
            await ClockCycles(dut.clk, 1)
        await ClockCycles(dut.clk, 10)
        bit = 0 if (int(dut.uio_oe.value) & 0x04) else 1
        rx_byte |= (bit << i)
        while (int(dut.uio_oe.value) & 0x04) != 0:
            await ClockCycles(dut.clk, 1)
    assert rx_byte == 0xCC
