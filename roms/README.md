# ROM images

[Polski](README.pl.md)

No ROM is stored in this repository. The CA80 monitor is the work of Stanisław Gardynik (MIK); its rights
are not ours to give. Put your own image on the SD card as `games/CA80/boot.rom`.

`boot.rom` starts at address 0000 and can be up to 48 KB long: the first 16 KB is socket U9, the next ones
U10 (4000) and U11 (8000). Sockets that the file does not reach hold RAM. `tools/make_rom.py` joins images.

Images the core was tested with (they are in the emulator [andrzejlisek/CA80](https://github.com/andrzejlisek/CA80), folder ROM):

| File | Size | MD5 | What it is | Keyboard setting |
|---|---|---|---|---|
| CA80_new.rom | 16 KB | 5ac7be7871d2bcb5570fa6c61690b75c | monitor of the new CA80 (MIK290), V3.01 | New CA80 |
| CA80.rom | 8 KB | fcc787a507c7c34ce4636e019151182c | monitor of the old CA80 (MIK90) | Old CA80 |

The first 8 KB of CA80_new.rom are the same as `M27C64A@DIP28-CA80N.BIN` in
[ZegarNotAvailable/CloneFactory](https://github.com/ZegarNotAvailable/CloneFactory)
(MD5 19912103f9bcded63403aa0c8880f759).
