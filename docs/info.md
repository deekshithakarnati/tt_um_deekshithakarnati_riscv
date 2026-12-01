## How it works

A 32-bit RISC-V (RV32I) processor core built on IHP 130nm CMOS5L (`8x4` tiles) designed as a programmable hardware protocol emulator.

## How to test

Assert `rst_n` low to reset all sequential state. Load 32-bit words via `ui_in[7:0]` while `uio_in[0]` is asserted, and inspect output bytes on `uo_out[7:0]` using `uio_in[2:1]`.

## External hardware

None required for basic digital verification; external pull-ups on a Pmod can be used for open-drain I2C testing.
