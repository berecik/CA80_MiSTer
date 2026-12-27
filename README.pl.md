# CA80 dla MiSTer FPGA

[English](README.md)

Rdzeń MiSTer mikrokomputera **CA80**, polskiego komputera edukacyjnego z procesorem Z80, zaprojektowanego
w latach 80. przez Stanisława Gardynika (MIK, Raszyn): klawiatura szesnastkowa z 24 klawiszami,
8-cyfrowy wyświetlacz siedmiosegmentowy i program monitora w pamięci ROM.

![Rdzeń CA80](docs/screen.png)

## Co działa

| Część | Stan |
|---|---|
| Z80 4 MHz (T80), przerwanie NMI 500 Hz | sprawdzone w symulacji i na prawdziwym MiSTerze |
| ROM monitora w gnieździe U9, RAM C000-FFFF (oraz 4000-BFFF tam, gdzie nie wczytano ROM-u) | symulacja i MiSTer |
| Systemowy 8255 (F0-F3): wyświetlacz, klawiatura | symulacja i MiSTer |
| Klawiatura nowego CA80 (MIK290) i starego (MIK90) | nowa: symulacja i MiSTer; stara: tylko symulacja |
| Z80 CTC (F8-FB) z przerwaniami; praca krokowa (zlecenie C) | symulacja i MiSTer |
| NMI z kanału 1 CTC (jak na płytce MIK290) | tylko symulacja |
| Sygnał klawisza (port EC) | symulacja: policzone impulsy; na MiSTerze nie odsłuchany |
| Wczytywanie programów: Intel HEX albo plik binarny pod C000 | symulacja i MiSTer |
| 8255 użytkownika (E0-E3) | same rejestry, nic nie jest podłączone |
| Wyjście magnetofonowe (ton 3,5 kHz na wyjściu dźwięku) | nie sprawdzone |
| Wejście magnetofonowe z pliku WAV na karcie SD (zlecenia 4, 5, 6) | symulacja i MiSTer (zlecenie 6 z rekordem końca) |
| Wejście magnetofonowe z przetwornika ADC (prawdziwy magnetofon) | nie sprawdzone |

## ROM

Monitora nie ma w tym repozytorium. Trzeba go wgrać na kartę SD jako `games/CA80/boot.rom`
(zobacz [roms/README.pl.md](roms/README.pl.md)). Bez niego wyświetlacz pozostaje ciemny.

## Obsługa

Skopiuj najnowszy `releases/CA80_RRRRMMDD.rbf` do `_Computer` na karcie SD, a ROM do `games/CA80/boot.rom`.
Skrypt `get_ca80_rom.sh` (wgraj go do `Scripts`) pobiera ROM monitora i sprawdza go; `get_ca80_rom.sh old`
bierze monitor starego CA80. Z plikiem `downloader_CA80_MiSTer.ini` obok `downloader.ini` MiSTer Downloader
sam aktualizuje rdzeń.

| Klawisz CA80 | Klawisz PC |
|---|---|
| 0-9, A-F, G, M | te same klawisze (cyfry także na klawiaturze numerycznej) |
| = | Enter albo = |
| . | kropka, przecinek albo spacja |
| F1-F4 (Z, Y, X, W w starym CA80) | F1-F4 albo Z, Y, X, W |
| panel z klawiszami | F5 |
| plik z taśmą: odtwarzanie albo pauza, przewinięcie | F6, F7 |

Po starcie wyświetlacz pokazuje `CA80`. Zlecenie to jeden klawisz, potem liczby szesnastkowe rozdzielone `.`
i zakończone `=`. `M` zawsze wraca do monitora. Przykłady: `D C000 =` pokazuje pamięć (potem `=` następna
komórka, `.` poprzednia), `G C000 =` uruchamia program, `C` i kolejne `=` wykonują po jednym rozkazie,
`0` pokazuje zegar.

Menu (F12): wczytanie programu (Intel HEX albo plik binarny pod C000), wczytanie innego ROM-u, plik z taśmą
i wejście magnetofonowe, rodzaj klawiatury, wielkość RAM, źródło NMI, kolor wyświetlacza, panel z klawiszami,
reset. Reset nie kasuje pamięci RAM, tak jak prawdziwy przycisk.

### Magnetofon

CA80 zapisuje programy jako paczki tonu. Rdzeń odtwarza ten ton na wyjściu dźwięku (zlecenia `4` i `5`),
więc nagranie można zrobić dowolnym magnetofonem albo komputerem. Wczytywanie:

1. Zapisz nagranie jako plik WAV (PCM, mono albo stereo, od 8 do 32 bitów, dowolna częstotliwość próbkowania;
   używany jest pierwszy kanał) w `games/CA80` i wybierz go w menu: *Tape file (WAV)*. Pod wyświetlaczem
   pojawi się wąski pasek.
2. Wpisz `6`, nazwę programu (liczbę, na przykład `12`) i `=`.
3. Naciśnij F6. Pasek robi się zielony i przesuwa się; wyświetlacz pokazuje nazwę i adres każdego odczytanego
   rekordu. Po rekordzie końcowym monitor wraca sam. F6 wstrzymuje, F7 przewija na początek; czerwony pasek
   oznacza, że plik nie jest plikiem WAV.

Przy ustawieniu *Tape input: ADC* rdzeń słucha wejścia dźwięku MiSTera (jeszcze nie sprawdzone).
`sim/programs/hello_tape.wav` to nagranie programu przykładowego pod nazwą `12`, zrobione przez rdzeń
w symulacji: `4 C000 . C01A . 12 =` oraz `5 C000 . 12 =`.

## Budowanie i testy

- `tools/compile.sh` kompiluje w Quartusie 17.0.2 w dockerze; wynik to `build/CA80_RRRRMMDD.rbf`.
- `sim/run_tests.sh NOWY_MONITOR.rom [STARY_MONITOR.rom]` uruchamia testy w Verilatorze (13 testów).
- `sim/obj_dir/test_ca80 boot.rom obraz.png milisekundy "300:d,500:c,..."` uruchamia rdzeń z naciskaniem
  klawiszy i zapisuje obraz.
- `tools/make_rom.py` łączy kilka obrazów ROM w jeden `boot.rom`.

## Źródła wiedzy

- Listing monitora MIK08 (źródło monitora nowego CA80 z komentarzami), z
  [ZegarNotAvailable/CloneFactory](https://github.com/ZegarNotAvailable/CloneFactory) (Manuals)
- [andrzejlisek/CA80](https://github.com/andrzejlisek/CA80): emulator; matryce klawiatur obu generacji
- [Mikrokomputer CA80](https://embedded.priv.pl/pl/projekty/mikrokomputer-ca80/mikrokomputer-ca80): opis
- [bienata/CA80](https://github.com/bienata/CA80): programy i adresy procedur systemowych
- [PAMPKIN/Archiwum_MIK_CA80](https://github.com/PAMPKIN/Archiwum_MIK_CA80): skany zeszytów MIK

## Licencja

GPL-3.0 lub nowsza. Procesor to T80 (zobacz `rtl/T80`), szkielet to folder `sys` projektu MiSTer.
Panel z klawiszami używa czcionki Terminus Font 8x16, autor Dimitar Zhekov (SIL Open Font License 1.1).
Plan i otwarte sprawy: [docs/PLAN.pl.md](docs/PLAN.pl.md).
