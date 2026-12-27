#!/bin/bash
# get_ca80_rom.sh: downloads the CA80 monitor ROM, checks it and puts it in games/CA80 as boot.rom.
# The ROM is the work of Stanislaw Gardynik (MIK) and is not part of the core. It is taken from the emulator
# https://github.com/andrzejlisek/CA80 (folder ROM). An existing boot.rom is never replaced.
# Usage: get_ca80_rom.sh [new|old] [target directory]     (run it once from the MiSTer Scripts menu)
#   new = monitor of the new CA80 (MIK290), the default; old = monitor of the old CA80 (MIK90): set
#   "Keyboard: Old CA80" in the core menu for that one.
BASE="https://raw.githubusercontent.com/andrzejlisek/CA80/6e8e634cd759d6fb59baf2b4e1845e93ebb9cdee/ROM"
case "${1:-new}" in
	new) SUM=0903d5644902b2016629d71798a99450840c00fd0edbc865cab5074bd0ce5028; SRC=CA80_new.rom;;
	old) SUM=ea2ef82357921950b70ae367ed8f430597f0eea1e6e6beb4eebcd308da67ba2e; SRC=CA80.rom;;
	*) echo "usage: get_ca80_rom.sh [new|old] [target directory]"; exit 1;;
esac
DIR="${2:-/media/fat/games/CA80}"
CA=""; [ -f /etc/ssl/certs/cacert.pem ] && CA="--cacert /etc/ssl/certs/cacert.pem"
fail() { echo "ERROR: $1"; exit 1; }
if [ -e "$DIR/boot.rom" ]; then echo "$DIR/boot.rom is already there, not changed"; exit 0; fi
TMP="$(mktemp -d)" || fail "no temporary directory"
trap 'rm -rf "$TMP"' EXIT
echo "Downloading $SRC"
curl $CA -s -S -f -L -m 120 -o "$TMP/f" "$BASE/$SRC" || fail "cannot download $SRC"
echo "$SUM  $TMP/f" | sha256sum -c - >/dev/null 2>&1 || fail "wrong checksum: $SRC"
mkdir -p "$DIR" && cp "$TMP/f" "$DIR/boot.rom.new" && mv "$DIR/boot.rom.new" "$DIR/boot.rom" || fail "cannot write $DIR/boot.rom"
echo "Done: $DIR/boot.rom"
