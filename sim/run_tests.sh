#!/bin/sh
# run_tests.sh: simulator tests of the core. Usage: run_tests.sh NEW_MONITOR.rom [OLD_MONITOR.rom]
# The ROM images are not part of the repository (see roms/README.md).
cd "$(dirname "$0")" && make -s obj_dir/test_ca80 >/dev/null || exit 1
T=./obj_dir/test_ca80; N="$1"; O="$2"; mkdir -p out; fail=0
check() { # name, expected display, actual last line
	case "$3" in *"display: [$2]"*) echo "ok    $1";; *) echo "FAIL  $1: wanted [$2], got: $3"; fail=1;; esac
}
check "start: CA80 prompt"            "    CA80" "$($T "$N" out/t1.png 300 | tail -1)"
check "D: memory view, next cell"     "d0001 00" "$($T "$N" out/t2.png 1700 "300:d,500:0,+150:0,+150:0,+150:0,+150:=,+300:=" | tail -1)"
check "HEX load, G C000, monitor calls" "HELL0   " "$($T "$N" out/t3.png 1300 "200:load:programs/hello.hex,300:g,450:c,+120:0,+120:0,+120:0,+120:=" | tail -1)"
check "program reads keys (CI)"       "HELL0 02" "$($T "$N" out/t4.png 1700 "200:load:programs/hello.hex,300:g,450:c,+120:0,+120:0,+120:0,+120:=,+300:5,+200:a" | tail -1)"
check "binary load at C000"           "HELL0   " "$($T "$N" out/t5.png 1300 "200:load:programs/hello_c000.raw,300:g,450:c,+120:0,+120:0,+120:0,+120:=" | tail -1)"
check "M key returns to the monitor"  "    CA80" "$($T "$N" out/t6.png 1700 "200:load:programs/hello.hex,300:g,450:c,+120:0,+120:0,+120:0,+120:=,1400:m" | tail -1)"
check "C: single step (CTC interrupt)" "CC003 00" "$($T "$N" out/t7.png 1300 "200:load:programs/nop.hex,300:c,+300:=,+300:=,+300:=" | tail -1)"
check "clock counts seconds"          "00 00 02" "$($T "$N" out/t8.png 2400 "300:0" | tail -1)"
check "NMI from CTC channel 1"        "00 00 02" "$(CTCNMI=1 $T "$N" out/t9.png 2400 "300:0" | tail -1)"
check "reset keeps the RAM"           "dC000 31" "$($T "$N" out/t10.png 1800 "200:load:programs/hello.hex,300:reset,600:d,800:c,+150:0,+150:0,+150:0,+150:=" | tail -1)"
# the tape test plays a 10 s recording in real time: the longest test by far
check "tape: WAV file, command 6, end record" "dC001 66" "$($T "$N" out/t11.png 12300 "100:tape:programs/hello_tape.wav,300:6,+120:1,+120:2,+120:=,800:play,11300:d,+120:c,+120:0,+120:0,+120:1,+120:=" | grep ^display)"
if [ -n "$O" ]; then
	check "old monitor, old keyboard: start" "    CA80" "$(OLD=1 $T "$O" out/o1.png 300 | tail -1)"
	check "old monitor, old keyboard: D C000" "dC001 00" "$(OLD=1 $T "$O" out/o2.png 1500 "300:d,500:c,+150:0,+150:0,+150:0,+150:=,+200:=" | tail -1)"
fi
exit $fail
