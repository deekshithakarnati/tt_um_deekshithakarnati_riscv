# RV32I Programmable Protocol Emulator ASIC (`tt_um_deekshithakarnati_riscv`)

![RV32I SoC Architecture](docs/architecture.svg)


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
3. Set `uio_in[7] = 0` to run the core and observe protocol waveforms on `uo_out[7:0]` and `uio[6:0]`.

## External hardware

None required for push-pull UART and SPI; external pull-up resistors (e.g., 4.7 kΩ to 3.3 V on a Pmod) are used for open-drain I2C testing.

## Verification & Physical Signoff

* **RTL & Gate-Level Verification:** Verified across 5 automated cocotb testbenches (`UART TX`, `UART RX`, `SPI Master`, `Open-Drain I2C`, and `Dallas 1-Wire`) in both behavioral RTL (`test`) and post-synthesis gate-level (`gl_test`) simulations.
* **Silicon Signoff (`IHP 130nm CMOS5L`):** Hardened on an `8x4` Tiny Tapeout floorplan (`1724.16 µm × 710.64 µm`) using LibreLane, closing `25 MHz` (`40 ns`) setup/hold timing in the worst-case slow corner (`nom_slow_1p08V_125C`) with zero KLayout DRC or LVS violations.

## AI-Assisted Design & Verification Workflow

AI assistance (Gemini) was used as an engineering collaborator during microarchitecture refinement (designing the `WAIT_UNTIL` hardware cycle-deadline timer and per-pin `UIO_OE` open-drain latching scheme), developing the cocotb protocol testbenches and `tools/asm.py` assembler, and optimizing LibreLane timing closure (`CLOCK_PERIOD: 40`) and KLayout DRC signoff configuration. All RTL modules, assembly firmware examples, and physical layout reports were independently simulated, verified, and signed off through the Tiny Tapeout CI pipeline.
