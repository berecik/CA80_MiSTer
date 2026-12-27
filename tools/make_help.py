#!/usr/bin/env python3
# make_help.py: makes rtl/help_text.hex and rtl/help_font.hex (the key panel under the display) from help/keys.txt.
# The panel is 80 x 10 characters of 8x16 pixels (help/font8x16.hex, drawn bold).
# In the text {0}-{5} choose the colour: white, yellow, green, red, blue, grey.
import os

P = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H = 80, 10
page = [[(" ", 0)] * W for _ in range(H)]
for y, l in enumerate(open(P + "/help/keys.txt", encoding="utf8").read().rstrip("\n").split("\n")):
    x, k, i = 0, 0, 0
    while i < len(l):
        if l[i] == "{" and l[i + 2 : i + 3] == "}":
            k = int(l[i + 1])
            i += 3
            continue
        assert x < W and y < H, (l, x, y)
        page[y][x] = (l[i], k)
        x += 1
        i += 1
rows = [l.split() for l in open(P + "/help/font8x16.hex") if not l.startswith("#")]
assert len(rows) == 95
with open(P + "/rtl/help_font.hex", "w") as f:  # address = character (7 bits), row (4 bits)
    for c in range(128):
        g = [int(v, 16) for v in rows[c - 32]] if 32 <= c < 127 else [0] * 16
        f.write(" ".join("%02X" % ((v | v >> 1) & 255) for v in g) + "\n")
with open(P + "/rtl/help_text.hex", "w") as f:  # address = row (4 bits), column (7 bits); value = colour (3 bits), character (7 bits)
    for y in range(16):
        f.write(" ".join("%03X" % (page[y][x][1] << 7 | ord(page[y][x][0]) if y < H and x < W else 0x20) for x in range(128)) + "\n")
