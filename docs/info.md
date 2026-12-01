## How it works

This ASIC implements a general-purpose, reprogrammable 32-bit RISC-V (`RV32I`) protocol emulator built on IHP 130nm CMOS5L (`8x4` tiles). Rather than hardcoding fixed UART, SPI, or I2C state machines, the processor pairs a full RV32I integer core (`fetch`, `decoder`, `regfile`, `alu`) with:

1. **Post-Fabrication Bootloader & 512-Byte Instruction RAM (`IMEM`):** Asserting `uio_in[7]` (`prog_mode = 1`) holds the CPU in reset and streams 32-bit RV32I instructions 1 byte at a time from `ui_in[7:0]` on each rising edge of `uio_in[6]`. Dropping `uio_in[7]` to `0` starts execution at `PC = 0`.
2. **Hardware Cycle-Deadline Stall (`WAIT_UNTIL`):** Writing a target cycle count to `0x4000_0014` stalls the instruction fetch unit until the free-running 32-bit cycle counter (`0x4000_0010`) matches the target timestamp, eliminating branch/loop jitter for single-cycle edge accuracy.
3. **Memory-Mapped Push-Pull & Open-Drain GPIO (`MMIO`):**
   - `0x4000_0000` (`UO_OUT`): Drives push-pull outputs `uo_out[7:0]`.
   - `0x4000_0004` (`UIO_OUT`) & `0x4000_0008` (`UIO_OE`): Controls bidirectional latches and per-pin output enables on `uio[6:0]` for true open-drain I2C (`SDA`/`SCL`) and tri-state buses.
   - `0x4000_000C` (`PIN_IN`): Atomically samples `{16'b0, uio_in[7:0], ui_in[7:0]}`.

## How to test

1. Assemble any RV32I protocol program with `python3 tools/asm.py examples/uart_tx.s`.
2. Hold `uio_in[7] = 1`, pulse `rst_n` low then high, and clock 4 bytes per instruction word via `ui_in[7:0]` using rising edges on `uio_in[6]`.
3. Set `uio_in[7] = 0` to run the core and observe protocol waveforms on `uo_out[7:0]` and `uio[6:0]`.

## External hardware

None required for push-pull UART and SPI; external pull-up resistors (e.g., 4.7 kΩ to 3.3 V on a Pmod) are used for open-drain I2C testing.
