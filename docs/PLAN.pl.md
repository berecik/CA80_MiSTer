# Rdzeń CA80: plan i otwarte sprawy

[English](PLAN.md)

## Sprzęt, tak jak zbudowano go w rdzeniu

| Element | Wartość | Źródło |
|---|---|---|
| Procesor | Z80A, 4 MHz | listing MIK08 |
| NMI | 500 Hz; na MIK290 to wyjście kanału 1 CTC (1 kHz) podzielone przez 2 | listing MIK08, CloneFactory |
| Pamięć | 4 gniazda po 16 KB: U9 0000 (monitor), U10 4000, U11 8000, U12 C000 (RAM; monitor używa FF8D-FFFF) | emulator, CloneFactory |
| Systemowy 8255, F0-F3, tryb 90h | PA wejście: PA7 magnetofon, PA6-PA1 klawisze (PA6-PA4 na starej płytce), PA0 = 1 tylko z emulatorem MSID; PB wyjście: segmenty A-G i kropka, stan niski = świeci; PC wyjście: PC7-PC5 cyfra (0 = prawa), PC4 magnetofon, PC3-PC0 linie klawiatury | listing MIK08, emulator |
| Klawiatura nowa | 4 wiersze (PC0-PC3 w stanie niskim) x 6 kolumn: `M E C F1 D F`, `G A 8 F2 9 B`, `. 6 4 F3 5 7`, `= 2 0 F4 1 3` na PA1-PA6 | tablica TKLAW w listingu |
| Klawiatura stara | PC0-PC3 = numer jednej z 10 linii, po 2-3 klawisze na PA4-PA6 | emulator |
| Z80 CTC, F8-FB | kanał 0: praca krokowa (przerwanie 160 taktów po starcie); kanał 1: 1 kHz | listing MIK08 |
| 8255 użytkownika | E0-E3 | bienata/CA80 |
| EC | każdy zapis = jeden impuls generatora dźwięku | listing MIK08, emulator |
| FC | kasuje przerzutnik INT (płytki bez CTC); nie zbudowane | listing MIK08 |
| E8-EB | 8255 emulatora MSID; nie zbudowane | listing MIK08 |

Praca krokowa zależy od dokładnego czasu CTC: przerwanie musi przyjść w trakcie pierwszego rozkazu programu
użytkownika. Liczenie zaczyna się 5 taktów procesora po zapisie; w symulacji działają wartości od 4 do 7.

## Zrobione

1. Procesor, pamięć, systemowy 8255, NMI, wyświetlacz na ekranie, panel z klawiszami
2. Klawiatury obu generacji
3. CTC z łańcuchem przerwań, praca krokowa
4. Wczytywanie plików Intel HEX i binarnych, ROM z boot.rom
5. Pierwsze uruchomienie na prawdziwym MiSTerze (2026-12-27): monitor, klawisze, zegar, wczytanie HEX, start programu, praca krokowa
6. Wejście magnetofonowe: plik WAV z karty SD odtwarzany w czasie rzeczywistym, detektor tonu, wejście ADC (rtl/tape.sv)

## Otwarte

- Następny krok: wejście magnetofonowe na prawdziwym MiSTerze. Gotowe do uruchomienia, około 10 minut: `tools/mister_test.sh build/CA80_20261228.rbf` (MiSTer musi być w menu), potem obejrzeć `build/live/07-tape-playing` do `10-tape-run`: oczekiwane `CA80` po rekordzie końca, `dC000 31`, `HELLO 01`. Po udanym teście: wiersze stanu w README, `releases/`, `tools/make_db.py`
- Magnetofon: wypróbować wejście ADC z prawdziwym magnetofonem, sprawdzić wyjście z prawdziwym CA80, zapis do pliku
- Dźwięk: odsłuch na MiSTerze; długość impulsu prawdziwego generatora nie jest znana (przyjęto 1 ms)
- Stary CA80 na prawdziwym MiSTerze (pozostałe testy na żywo uruchamia tools/mister_test.sh)
- Port użytkownika E0-E3 na złączu użytkownika MiSTera; płytki rozszerzeń MIK (pozytywka, zegar)
- Zestaw programów przykładowych i krótki kurs na karcie SD
- Prawa do ROM-u monitora: zapytać następcę autora (ESK), zanim jakikolwiek ROM zostanie opublikowany
