# CA80 core: plan and open points

[Polski](PLAN.pl.md)

## Hardware, as built in the core

| Item | Value | Source |
|---|---|---|
| CPU | Z80A, 4 MHz | MIK08 listing |
| NMI | 500 Hz; on MIK290 it is CTC channel 1 output (1 kHz) divided by 2 | MIK08 listing, CloneFactory |
| Memory | 4 sockets of 16 KB: U9 0000 (monitor), U10 4000, U11 8000, U12 C000 (RAM; the monitor uses FF8D-FFFF) | emulator, CloneFactory |
| System 8255, F0-F3, mode 90h | PA in: PA7 tape, PA6-PA1 keys (PA6-PA4 on the old board), PA0 = 1 only with the MSID emulator; PB out: segments A-G and dot, low = lit; PC out: PC7-PC5 digit (0 = right), PC4 tape, PC3-PC0 key lines | MIK08 listing, emulator |
| Keyboard, new | 4 rows (PC0-PC3 low) x 6 columns: `M E C F1 D F`, `G A 8 F2 9 B`, `. 6 4 F3 5 7`, `= 2 0 F4 1 3` on PA1-PA6 | table TKLAW in the listing |
| Keyboard, old | PC0-PC3 = number of one of 10 lines, 2-3 keys each on PA4-PA6 | emulator |
| Z80 CTC, F8-FB | channel 0: single step (interrupt 160 clocks after the start); channel 1: 1 kHz | MIK08 listing |
| User 8255 | E0-E3 | bienata/CA80 |
| EC | any write = one pulse of the sound generator | MIK08 listing, emulator |
| FC | clears the INT flip-flop (boards without CTC); not built | MIK08 listing |
| E8-EB | 8255 of the MSID emulator; not built | MIK08 listing |

Single step depends on exact CTC timing: the interrupt must arrive during the first instruction of the user
program. The count starts 5 CPU clocks after the write strobe; values 4 to 7 work in simulation.

## Done

1. CPU, memory, system 8255, NMI, display on the screen, key panel
2. Keyboards of both generations
3. CTC with the interrupt chain, single step
4. Loading of Intel HEX and binary files, ROM from boot.rom
5. First run on a real MiSTer (2026-12-27): monitor, keys, clock, HEX loading, program start, single step
6. Tape input: WAV file from the SD card played in real time, tone detector, ADC input (rtl/tape.sv)

## Open

- Next: tape input on the real MiSTer. Ready to run, about 10 minutes: `tools/mister_test.sh build/CA80_20261228.rbf` (the MiSTer must be in the menu), then look at `build/live/07-tape-playing` to `10-tape-run`: expected `CA80` after the end record, `dC000 31`, `HELLO 01`. After a pass: README status rows, `releases/`, `tools/make_db.py`
- Tape: try the ADC input with a real recorder, check the output with a real CA80, save to a file
- Sound: listen on the MiSTer; the pulse length of the real generator is not known (1 ms assumed)
- Old CA80 on the real MiSTer (tools/mister_test.sh runs the other live tests)
- User port E0-E3 on the MiSTer user connector; MIK extension boards (music box, real-time clock)
- A set of example programs and a short course on the SD card
- Rights to the monitor ROM: ask the author's successor (ESK) before any ROM is published
