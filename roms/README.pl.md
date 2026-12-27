# Obrazy ROM

[English](README.md)

W tym repozytorium nie ma żadnego ROM-u. Monitor CA80 jest dziełem Stanisława Gardynika (MIK); nie mamy
praw, żeby go rozdawać. Własny obraz trzeba wgrać na kartę SD jako `games/CA80/boot.rom`.

`boot.rom` zaczyna się od adresu 0000 i może mieć do 48 KB: pierwsze 16 KB to gniazdo U9, następne
U10 (4000) i U11 (8000). W gniazdach, do których plik nie sięga, jest RAM. `tools/make_rom.py` łączy obrazy.

Obrazy, z którymi rdzeń był sprawdzany (są w emulatorze [andrzejlisek/CA80](https://github.com/andrzejlisek/CA80), folder ROM):

| Plik | Wielkość | MD5 | Co to jest | Ustawienie klawiatury |
|---|---|---|---|---|
| CA80_new.rom | 16 KB | 5ac7be7871d2bcb5570fa6c61690b75c | monitor nowego CA80 (MIK290), V3.01 | New CA80 |
| CA80.rom | 8 KB | fcc787a507c7c34ce4636e019151182c | monitor starego CA80 (MIK90) | Old CA80 |

Pierwsze 8 KB pliku CA80_new.rom jest takie samo jak `M27C64A@DIP28-CA80N.BIN` w
[ZegarNotAvailable/CloneFactory](https://github.com/ZegarNotAvailable/CloneFactory)
(MD5 19912103f9bcded63403aa0c8880f759).
