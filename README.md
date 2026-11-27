# Femto-8

Femto-8 is an 8-bit virtual CPU

- 16-bit fixed width instructions
- 16 instructions ISA
- 64KB memory with a 16-bit memory address width
- 13 general purpose 8-bit unsigned integer registers

## Usage

Run `make` for a debug build or `make release` for a release build.

Thereafter:

```
./bin/femto path/to/binary.hex
```

Alternatively, use `make run ROM="path/to/binary.hex"` to compile and run a debug build directly.

Once the program exits, values of all the registers and memory from `0xF001` to `0xF400` (both inclusive, exactly 1024 bytes) is dumped into `stdout`.

## Docs

Find detailed docs on the virtual CPU in `docs/`

## Examples

The `example/` directory contains some Femto-8 ASM files, and their compiled binaries, compiled with [Femto-8 Assembler](#c-compiler-and-assembler)

## C compiler and Assembler

Check out the assembler, and ongoing C compiler efforts at [paltze/femtocc](https://github.com/paltze/femtocc)

## License

This project is licensed under the MIT License. See the LICENSE file for details.
