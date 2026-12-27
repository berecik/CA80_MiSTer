# CA80 for MiSTer FPGA

[Polski](README.pl.md)

A MiSTer core of the **CA80**, the Polish Z80 learning computer designed by Stanisław Gardynik (MIK, Raszyn)
in the 1980s: a hexadecimal keyboard of 24 keys, an 8-digit 7-segment display and a monitor program in ROM.

![CA80 core](docs/screen.png)

## What works

| Part | State |
|---|---|
| Z80 at 4 MHz (T80), 500 Hz NMI | tested in simulation and on a real MiSTer |
| Monitor ROM in socket U9, RAM C000-FFFF (and 4000-BFFF where no ROM is loaded) | simulation and MiSTer |
| System 8255 (F0-F3): display, keyboard | simulation and MiSTer |
| Keyboard of the new CA80 (MIK290) and of the old one (MIK90) | new: simulation and MiSTer; old: simulation only |
| Z80 CTC (F8-FB) with interrupts; single step (command C) | simulation and MiSTer |
| NMI from CTC channel 1 (as wired on MIK290) | simulation only |
| Key beep (port EC) | simulation: pulses counted; not listened to on the MiSTer |
| Loading programs: Intel HEX, or binary at C000 | simulation and MiSTer |
| User 8255 (E0-E3) | registers only, nothing is connected |
| Tape output (3.5 kHz tone on the audio output) | not tested |
| Tape input from a WAV file on the SD card (commands 4, 5, 6) | simulation and MiSTer (command 6 with an end record) |
| Tape input from the ADC (a real recorder) | not tested |

## ROM

The monitor is not part of this repository. Put it on the SD card as `games/CA80/boot.rom`
(see [roms/README.md](roms/README.md)). Without it the display stays dark.

## Use

Copy the newest `releases/CA80_YYYYMMDD.rbf` to `_Computer` on the SD card and the ROM to `games/CA80/boot.rom`.
The script `get_ca80_rom.sh` (put it in `Scripts`) downloads the monitor ROM and checks it; `get_ca80_rom.sh old`
takes the monitor of the old CA80. With `downloader_CA80_MiSTer.ini` next to `downloader.ini` the MiSTer Downloader
keeps the core up to date.

| CA80 key | PC key |
|---|---|
| 0-9, A-F, G, M | the same keys (digits also on the keypad) |
| = | Enter or = |
| . | period, comma or Space |
| F1-F4 (Z, Y, X, W on the old CA80) | F1-F4 or Z, Y, X, W |
| key panel on/off | F5 |
| tape file: play or pause, rewind | F6, F7 |

After the start the display shows `CA80`. A command is one key, then hexadecimal numbers separated by `.`
and ended by `=`. `M` always returns to the monitor. Examples: `D C000 =` shows memory (then `=` next cell,
`.` previous one), `G C000 =` runs a program, `C` and then `=` runs one instruction at a time, `0` shows the clock.

Menu (F12): load a program (Intel HEX, or a binary file to C000), load another ROM, tape file and tape input,
keyboard type, RAM size, NMI source, display colour, key panel, reset. Reset keeps the RAM, like the real button.

### Tape

The CA80 saves programs as bursts of a tone. The core plays that tone on the audio output (commands `4` and `5`),
so a recording can be made with any recorder or PC. To load one:

1. Save the recording as a WAV file (PCM, mono or stereo, 8 to 32 bits, any sample rate; the first channel is
   used) in `games/CA80` and choose it in the menu: *Tape file (WAV)*. A thin bar appears under the display.
2. Type `6`, the name of the program (a number, for example `12`) and `=`.
3. Press F6. The bar turns green and moves; the display shows the name and the address of each record read.
   After the end record the monitor comes back by itself. F6 pauses, F7 rewinds; a red bar means the file is
   not a WAV file.

With *Tape input: ADC* the core listens to the audio input of the MiSTer instead (not tested yet).
`sim/programs/hello_tape.wav` is a recording of the example program under the name `12`, made by the core in
simulation: `4 C000 . C01A . 12 =` and `5 C000 . 12 =`.

## Build and test

- `tools/compile.sh` compiles with Quartus 17.0.2 in docker; the result is `build/CA80_YYYYMMDD.rbf`.
- `sim/run_tests.sh NEW_MONITOR.rom [OLD_MONITOR.rom]` runs the Verilator tests (13 tests).
- `sim/obj_dir/test_ca80 boot.rom picture.png milliseconds "300:d,500:c,..."` runs the core with key presses
  and saves the picture.
- `tools/make_rom.py` joins several ROM images into one `boot.rom`.

## Sources of knowledge

- MIK08 monitor listing (commented source of the monitor for the new CA80), from
  [ZegarNotAvailable/CloneFactory](https://github.com/ZegarNotAvailable/CloneFactory) (Manuals)
- [andrzejlisek/CA80](https://github.com/andrzejlisek/CA80): emulator; keyboard matrices of both generations
- [Mikrokomputer CA80](https://embedded.priv.pl/pl/projekty/mikrokomputer-ca80/mikrokomputer-ca80): description
- [bienata/CA80](https://github.com/bienata/CA80): programs and system procedure addresses
- [PAMPKIN/Archiwum_MIK_CA80](https://github.com/PAMPKIN/Archiwum_MIK_CA80): scans of the MIK booklets

## Licence

GPL-3.0 or later. The CPU is T80 (see `rtl/T80`), the framework is the MiSTer `sys` folder.
The key panel uses the Terminus Font 8x16 by Dimitar Zhekov (SIL Open Font License 1.1).
The plan and open points: [docs/PLAN.md](docs/PLAN.md).
