#!/usr/bin/env python3
# make_rom.py: builds boot.rom for the core from one or more ROM images.
# Usage: make_rom.py boot.rom monitor.rom [4000:second.rom] [8000:third.rom]
# Each image goes to its 16 KB socket (U9 = 0000, U10 = 4000, U11 = 8000); an image shorter than the socket
# is repeated to fill it, as it is seen in the real computer. The images themselves are not changed.
import sys

if len(sys.argv) < 3:
    sys.exit(__doc__ or "usage: make_rom.py boot.rom monitor.rom [4000:second.rom] [8000:third.rom]")
sockets = {}
for arg in sys.argv[2:]:
    addr, _, name = arg.rpartition(":")
    addr = int(addr, 16) if addr else 0
    data = open(name, "rb").read()
    assert addr in (0x0000, 0x4000, 0x8000), "address must be 0000, 4000 or 8000"
    assert 0 < len(data) <= 0x4000 and len(data) & (len(data) - 1) == 0, "image size must be a power of 2, up to 16 KB"
    sockets[addr // 0x4000] = data * (0x4000 // len(data))
assert 0 in sockets, "the monitor ROM at 0000 is missing"
out = b"".join(sockets.get(i, b"\xff" * 0x4000) for i in range(max(sockets) + 1))
open(sys.argv[1], "wb").write(out)
print("%s: %d KB" % (sys.argv[1], len(out) // 1024))
