# RV32I Programmable Protocol Emulator ASIC (`tt_um_deekshithakarnati_riscv`)

A reprogrammable 32-bit RISC-V (`RV32I`) protocol emulator ASIC targeting **Tiny Tapeout IHP 130nm CMOS5L (`8x4` tiles)** for the **Tiny Tapeout × Jane Street Protocol Emulator Competition**.

## Architecture Overview

Instead of hardcoding fixed UART, SPI, or I2C state machines, this ASIC pairs a full 32-bit `RV32I` integer core with post-fabrication firmware loading and single-cycle deterministic timing hardware:

* **32-Bit RV32I Core (`cpu.v`, `fetch.v`, `decoder.v`, `regfile.v`, `alu.v`):** Executes integer arithmetic/logic, shifts, comparisons, `LUI`/`AUIPC`, `JAL`/`JALR`, all 6 conditional branches, and `LW`/`SW` instructions backed by 256-byte `IMEM` (64 instructions) and 128-byte `DMEM` (32 words).
* **Byte-Serial Post-Fabrication Bootloader (`project.v`):** Asserting `uio_in[7] = 1` (`prog_mode`) holds the CPU in reset and streams 32-bit instructions 1 byte at a time from `ui_in[7:0]` on each rising edge of `uio_in[6]`. Dropping `uio_in[7] = 0` starts execution at `PC = 0`.
* **Hardware Cycle-Deadline Stall (`WAIT_UNTIL`):** Writing a target cycle count to `0x4000_0014` stalls instruction fetch until the free-running 32-bit cycle counter (`0x4000_0010`) reaches that exact timestamp, eliminating loop/branch jitter.
* **Push-Pull & Open-Drain GPIO (`MMIO`):** Drives 8 push-pull outputs (`uo_out[7:0]`) and 7 bidirectional pins (`uio[6:0]`) with per-pin output-enable latches (`uio_oe[6:0]`) for true open-drain I2C and 1-Wire buses.

## MMIO Register Map

| Address | Register | Access | Description |
| :--- | :--- | :--- | :--- |
| `0x4000_0000` | `UO_OUT` | R/W | Push-pull outputs `uo_out[7:0]` (`UART_TX`, `SPI_SCK`, `SPI_MOSI`, `SPI_CS_N`) |
| `0x4000_0004` | `UIO_OUT` | R/W | Bidirectional output latches `uio_out[6:0]` (held `0` for open-drain protocols) |
| `0x4000_0008` | `UIO_OE` | R/W | Per-pin output enables `uio_oe[6:0]` (`1` = drive pin, `0` = high-Z release) |
| `0x4000_000C` | `PIN_IN` | RO | Atomic sample of `{16'b0, uio_in[7:0], ui_in[7:0]}` (`UART_RX`, `SPI_MISO`) |
| `0x4000_0010` | `CYCLE_CNT` | R/W | Free-running 32-bit hardware cycle counter |
| `0x4000_0014` | `WAIT_UNTIL` | WO | Stalls PC until `CYCLE_CNT` reaches the written target cycle timestamp |

## Included Protocol Firmware & Tooling

* `tools/asm.py`: Custom Python RV32I assembler supporting labels and pseudo-instructions (`li`, `mv`, `j`, `nop`, `ret`).
* `examples/uart_tx.s` & `examples/uart_rx.s`: Full-duplex 8N1 UART transmit (`0x55`) and receive (`0x3C`).
* `examples/spi_master.s`: SPI Mode 0 (`CPOL=0, CPHA=0`) master (`0xA5`).
* `examples/i2c_write.s`: True open-drain I2C master (`START`, `0x42`, `ACK`, `STOP`).
* `examples/onewire.s`: Open-drain Dallas 1-Wire reset pulse and `0xCC` bit-slot encoder.
* `test/test.py`: Automated cocotb RTL & gate-level verification suite for all 5 protocols.

## Quickstart

```bash
python3 tools/asm.py examples/uart_tx.s
cd test && make
