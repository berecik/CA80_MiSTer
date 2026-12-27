#!/bin/sh
# mister_test.sh: installs a build on the real MiSTer and runs the live tests; screenshots go to build/live/.
# Usage: tools/mister_test.sh [build/CA80_YYYYMMDD.rbf]      (default: the newest file in releases/)
# It refuses to start unless the MiSTer is in its menu (another session may be using it), and puts it back
# in the menu at the end. Only CA80 files on the card are touched. Look at the pictures afterwards:
#   01-start: CA80          02-memory: dC001 xx       03-clock: 00 00 0x (seconds since the start)
#   04-hex: HELLO 02        05-binary: HELLO 01       06-step: CC006 Cd
# Not covered (set them by hand in the menu): old keyboard with the old monitor, NMI from the CTC,
# red display, sound.
P="$(cd "$(dirname "$0")/.." && pwd)"
RBF="${1:-$(ls "$P"/releases/CA80_*.rbf | tail -1)}"
M="ssh -o ConnectTimeout=8 mister"; OUT="$P/build/live"; mkdir -p "$OUT"
[ "$($M cat /tmp/CORENAME 2>/dev/null)" = MENU ] || { echo "The MiSTer is not in its menu: somebody is using it. Stopped."; exit 2; }
N=$(basename "$RBF")
$M 'mkdir -p /media/fat/games/CA80 /media/fat/screenshots/CA80; test -e /media/fat/games/CA80/boot.rom' 2>/dev/null || { echo "games/CA80/boot.rom is missing on the card"; exit 1; }
scp -q "$RBF" mister:/media/fat/_Computer/$N 2>/dev/null || exit 1
scp -q "$P/sim/programs/hello.hex" mister:/media/fat/games/CA80/hello.hex 2>/dev/null
scp -q "$P/sim/programs/hello_c000.raw" mister:/media/fat/games/CA80/hello.bin 2>/dev/null
scp -q "$P/tools/mister_keys.py" mister:/tmp/ca80_keys.py 2>/dev/null
keys() { $M "python3 /tmp/ca80_keys.py '$1'" 2>/dev/null; }
shot() { # number-name
	$M 'echo screenshot > /dev/MiSTer_cmd; sleep 2; ls -t /media/fat/screenshots/CA80 | head -1' 2>/dev/null > "$OUT/.name"
	scp -q "mister:/media/fat/screenshots/CA80/$(cat "$OUT/.name")" "$OUT/$1.png" 2>/dev/null && echo "saved $1.png"
}
# the settings are kept in config/CA80.CFG: start from the defaults
$M "rm -f /media/fat/config/CA80.CFG; echo 'load_core /media/fat/_Computer/$N' > /dev/MiSTer_cmd; sleep 8; cat /tmp/CORENAME" 2>/dev/null
shot 01-start
keys 'dc000{enter}{enter}';                 shot 02-memory
keys 'm{wait}0{wait}{wait}';                shot 03-clock
# menu: line 1 = Load program (HEX), line 2 = Load binary, line 3 = Load ROM. In the file list the cursor does not
# start on the first file: h jumps to hello.*
keys 'm{f12}{wait}{enter}{wait}{wait}h{wait}{enter}{wait}{wait}gc000{enter}{wait}5a';  shot 04-hex
keys 'm{f12}{wait}{down}{wait}{enter}{wait}{wait}h{wait}{enter}{wait}{wait}gc000{enter}{wait}5'; shot 05-binary
# 7 = starts the monitor again (user PC = C000), then two single steps
keys 'm{wait}7{enter}{wait}c{wait}{enter}{wait}{enter}{wait}'; shot 06-step
$M 'rm -f /tmp/ca80_keys.py; echo "load_core /media/fat/menu.rbf" > /dev/MiSTer_cmd; sleep 6; cat /tmp/CORENAME' 2>/dev/null
echo "Pictures: $OUT"
