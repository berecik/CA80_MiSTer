// test_ca80: runs the CA80 core with a ROM image, presses keys, prints the display and saves the picture as PNG.
// Usage: test_ca80 boot.rom result.png milliseconds [keys]
//   keys: list of "ms:key" separated by commas; each key is held for 60 ms (HOLD=ms changes that).
//         key = 0-9 a-f g m . = z y x w (z-w = F1-F4), reset, or load:FILE (index 1 for .hex, 2 for other files).
//         "+N:key" = N ms after the previous one.
// Variables: OLD=1 (old keyboard), CTCNMI=1, NORAM=1 (RAM only at C000-FFFF), RED=1, NOHELP=1,
//            SHOW=ms (print the display every ms milliseconds), TRACE=N (print N opcode fetches), IOLOG=1.
#include "Vca80.h"
#include "verilated.h"
#include "Vca80___024root.h"
#include <zlib.h>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <sstream>
#include <vector>
static Vca80 *t;
static unsigned long tick;
static const int W = 640, H = 360;
static std::vector<unsigned char> frame(W * H * 3), shown(W * H * 3);

static void video() {
	static int x, y;
	static bool hb, vb;
	if (!t->ce_pix) return;
	if (!t->hblank && !t->vblank && x < W && y < H) {
		unsigned char *p = &frame[(y * W + x) * 3];
		p[0] = t->r; p[1] = t->g; p[2] = t->b;
		x++;
	}
	if (t->hblank && !hb) { if (!t->vblank) y++; x = 0; }
	if (t->vblank && !vb) { shown = frame; y = 0; }
	hb = t->hblank;
	vb = t->vblank;
}
static unsigned long spkEdges, tapeEdges;
// tape: TAPEOUT=file.wav records the tape output as the core plays it (3.5 kHz tone while PC4 is high),
// 44100 Hz, 8 bits, mono. "tape:FILE" in the key list mounts a WAV file as the SD image, "play" and "rewind"
// are the tape keys.
static std::vector<unsigned char> tapeFile, wavOut;
static void sdModel() {
	static int state, wait; static unsigned n, base;
	t->sd_buff_wr = 0;
	switch (state) {
	case 0: if (t->sd_rd) { state = 1; wait = 2000; } break;
	case 1: if (!--wait) { t->sd_ack = 1; base = t->sd_lba * 4096; n = 0; state = 2; wait = 4; } break;
	case 2:
		if (--wait) break;
		if (n == 4096) { t->sd_ack = 0; state = 0; break; }
		t->sd_buff_addr = n; t->sd_buff_dout = base + n < tapeFile.size() ? tapeFile[base + n] : 0xEE; t->sd_buff_wr = 1;
		n++; wait = 3;
		break;
	}
}
static void wavRecord() {
	static double next;      // in clocks
	if (tick < next) return;
	next += 40000000.0 / 44100;
	bool tone = (tick / 5714) & 1;   // 3.5 kHz
	wavOut.push_back(t->tape_out ? (tone ? 208 : 48) : 128);
}
static void wavSave(const char *name) {
	FILE *f = fopen(name, "wb");
	unsigned n = wavOut.size(), h[] = {36 + n, 16, 0x10001, 44100, 44100, 0x80001, n};
	fwrite("RIFF", 1, 4, f); fwrite(&h[0], 4, 1, f); fwrite("WAVEfmt ", 1, 8, f); fwrite(&h[1], 4, 5, f);
	fwrite("data", 1, 4, f); fwrite(&h[6], 4, 1, f); fwrite(wavOut.data(), 1, n, f);
	fclose(f);
}
static void step() {
	static bool spk, tape;
	static bool rec = getenv("TAPEOUT") != nullptr;
	sdModel();
	t->img_mounted = 0;
	t->clk = 1; t->eval();
	if (rec) wavRecord();
	video();
	if (t->speaker != spk) spkEdges++;
	if (t->tape_out != tape) tapeEdges++;
	spk = t->speaker; tape = t->tape_out;
	auto r = t->rootp;
	static int traceN = getenv("TRACE") ? atoi(getenv("TRACE")) : 0;
	static bool oldFetch;
	bool fetch = !r->ca80__DOT__m1_n && !r->ca80__DOT__mreq_n && !r->ca80__DOT__rd_n;
	static double traceFrom = getenv("TRACEFROM") ? atof(getenv("TRACEFROM")) : 0;
	if (traceN && tick / 40000.0 >= traceFrom && !fetch && oldFetch && !t->reset) { traceN--; printf("%9.3f ms fetch PC=%04X %02X\n", tick / 40000.0, (unsigned)r->ca80__DOT__a, r->ca80__DOT__fetch_q); }
	oldFetch = fetch;
	static bool ioLog = getenv("IOLOG");
	if (ioLog && r->ca80__DOT__io_wr && !r->ca80__DOT__io_wr_old && (r->ca80__DOT__a & 0xFC) != 0xF0) printf("%9.3f ms OUT %02X <- %02X\n", tick / 40000.0, r->ca80__DOT__a & 0xFF, r->ca80__DOT__cpu_do);
	t->clk = 0; t->eval();
	tick++;
}
static void png(const char *name) {
	std::vector<unsigned char> raw;
	for (int y = 0; y < H; y++) { raw.push_back(0); raw.insert(raw.end(), shown.begin() + y * W * 3, shown.begin() + (y + 1) * W * 3); }
	uLongf n = compressBound(raw.size());
	std::vector<unsigned char> z(n);
	compress(z.data(), &n, raw.data(), raw.size());
	FILE *f = fopen(name, "wb");
	auto chunk = [&](const char *type, const unsigned char *d, unsigned len) {
		unsigned char b[4] = {(unsigned char)(len >> 24), (unsigned char)(len >> 16), (unsigned char)(len >> 8), (unsigned char)len};
		fwrite(b, 1, 4, f); fwrite(type, 1, 4, f); if (len) fwrite(d, 1, len, f);
		unsigned c = crc32(crc32(0, (const Bytef *)type, 4), d, len);
		unsigned char cb[4] = {(unsigned char)(c >> 24), (unsigned char)(c >> 16), (unsigned char)(c >> 8), (unsigned char)c};
		fwrite(cb, 1, 4, f);
	};
	fwrite("\x89PNG\r\n\x1a\n", 1, 8, f);
	unsigned char h[13] = {0, 0, W >> 8, W & 255, 0, 0, H >> 8, H & 255, 8, 2, 0, 0, 0};
	chunk("IHDR", h, 13); chunk("IDAT", z.data(), n); chunk("IEND", nullptr, 0);
	fclose(f);
}
// the display as text: digits and letters where the pattern is known, otherwise the hex code in brackets
static std::string display() {
	static const struct { unsigned char code; const char *s; } tab[] = {
		{0x3F, "0"}, {0x06, "1"}, {0x5B, "2"}, {0x4F, "3"}, {0x66, "4"}, {0x6D, "5"}, {0x7D, "6"}, {0x07, "7"}, {0x7F, "8"}, {0x6F, "9"},
		{0x77, "A"}, {0x7C, "b"}, {0x39, "C"}, {0x5E, "d"}, {0x79, "E"}, {0x71, "F"}, {0x3D, "G"}, {0x76, "H"}, {0x38, "L"}, {0x73, "P"},
		{0x3E, "U"}, {0x50, "r"}, {0x54, "n"}, {0x5C, "o"}, {0x40, "-"}, {0x48, "="}, {0x08, "_"}, {0x00, " "}, {0x78, "t"}, {0x6E, "y"}, {0x1E, "J"}, {0x74, "h"}, {0x58, "c"}, {0x04, "i"}};
	std::string s = "[";
	for (int d = 7; d >= 0; d--) {
		unsigned v = (t->rootp->ca80__DOT__segments >> (d * 8)) & 0xFF;
		const char *c = nullptr;
		for (auto &e : tab) if (e.code == (v & 0x7F)) c = e.s;
		char b[8];
		if (c) s += c; else { snprintf(b, sizeof b, "<%02X>", v & 0x7F); s += b; }
		if (v & 0x80) s += ".";
	}
	return s + "]";
}
static void send(const std::string &file) {
	FILE *f = fopen(file.c_str(), "rb");
	if (!f) { printf("cannot open %s\n", file.c_str()); exit(1); }
	bool hex = file.size() > 4 && !strcasecmp(file.c_str() + file.size() - 4, ".hex");
	bool rom = file.size() > 4 && !strcasecmp(file.c_str() + file.size() - 4, ".rom");
	t->ioctl_index = rom ? 0 : hex ? 1 : 2;
	t->ioctl_download = 1;
	for (int i = 0; i < 8; i++) step();
	int c; unsigned addr = 0;
	while ((c = fgetc(f)) != EOF) {
		t->ioctl_addr = addr++; t->ioctl_dout = c; t->ioctl_wr = 1; step();
		t->ioctl_wr = 0; for (int i = 0; i < 7; i++) step();
	}
	fclose(f);
	t->ioctl_download = 0;
	for (int i = 0; i < 8; i++) step();
}
struct Event { double ms; int key; bool down; std::string file; };
int main(int argc, char **argv) {
	if (argc < 4) { printf("usage: test_ca80 boot.rom result.png milliseconds [keys]\n"); return 1; }
	t = new Vca80;
	t->old_keyboard = getenv("OLD") != nullptr;
	t->nmi_from_ctc = getenv("CTCNMI") != nullptr;
	t->ram_low = getenv("NORAM") == nullptr;
	t->red = getenv("RED") != nullptr;
	t->help = getenv("NOHELP") == nullptr;
	double hold = getenv("HOLD") ? atof(getenv("HOLD")) : 60;
	double show = getenv("SHOW") ? atof(getenv("SHOW")) : 0;
	t->reset = 1;
	for (int i = 0; i < 100; i++) step();
	// several ROM files: "a.rom,4000:b.rom" = the second one from address 4000
	{
		std::stringstream ss(argv[1]); std::string part;
		t->ioctl_index = 0; t->ioctl_download = 1;
		for (int i = 0; i < 8; i++) step();
		while (std::getline(ss, part, ',')) {
			unsigned addr = 0;
			auto c = part.find(':');
			if (c != std::string::npos) { addr = strtoul(part.substr(0, c).c_str(), nullptr, 16); part = part.substr(c + 1); }
			FILE *f = fopen(part.c_str(), "rb");
			if (!f) { printf("cannot open %s\n", part.c_str()); return 1; }
			int ch;
			while ((ch = fgetc(f)) != EOF) { t->ioctl_addr = addr++; t->ioctl_dout = ch; t->ioctl_wr = 1; step(); t->ioctl_wr = 0; step(); }
			fclose(f);
		}
		t->ioctl_download = 0;
	}
	for (int i = 0; i < 100; i++) step();
	t->reset = 0;
	// row 0 = M E C Z D F, row 1 = G A 8 Y 9 B, row 2 = . 6 4 X 5 7, row 3 = = 2 0 W 1 3
	const char *names = "meczdfga8y9b.64x57=20w13";
	std::vector<Event> ev;
	if (argc > 4) {
		std::stringstream ss(argv[4]); std::string item; double last = 0;
		while (std::getline(ss, item, ',')) {
			auto c = item.find(':');
			double ms = item[0] == '+' ? last + atof(item.c_str() + 1) : atof(item.c_str());
			last = ms;
			std::string k = item.substr(c + 1);
			if (k == "reset") { ev.push_back({ms, -1, true, ""}); ev.push_back({ms + 5, -1, false, ""}); }
			else if (k.rfind("load:", 0) == 0) ev.push_back({ms, -2, true, k.substr(5)});
			else if (k.rfind("tape:", 0) == 0) ev.push_back({ms, -3, true, k.substr(5)});
			else if (k == "play") ev.push_back({ms, -4, true, ""});
			else if (k == "rewind") ev.push_back({ms, -5, true, ""});
			else {
				const char *p = strchr(names, k[0]);
				if (!p) { printf("unknown key %s\n", k.c_str()); return 1; }
				ev.push_back({ms, int(p - names), true, ""}); ev.push_back({ms + hold, int(p - names), false, ""});
			}
		}
	}
	double total = atof(argv[3]);
	std::string lastShown;
	bool tapeInOld = false; unsigned long tapeInEdges = 0;
	unsigned long nextShow = 0;
	while (tick < total * 40000) {
		double ms = tick / 40000.0;
		for (auto &e : ev) if (e.ms >= 0 && ms >= e.ms) {
			if (e.key == -1) t->reset = e.down;
			else if (e.key == -2) send(e.file);
			else if (e.key == -3) {
				FILE *f = fopen(e.file.c_str(), "rb");
				if (!f) { printf("cannot open %s\n", e.file.c_str()); return 1; }
				tapeFile.resize(64 << 20); tapeFile.resize(fread(tapeFile.data(), 1, tapeFile.size(), f)); fclose(f);
				t->img_size = tapeFile.size(); t->img_mounted = 1;
				t->clk = 1; t->eval(); t->clk = 0; t->eval(); t->img_mounted = 0;
			}
			else if (e.key == -4 || e.key == -5) {
				(e.key == -4 ? t->tape_play : t->tape_rewind) = 1; step();
				t->tape_play = t->tape_rewind = 0;
			}
			else if (e.down) t->keys |= 1u << e.key; else t->keys &= ~(1u << e.key);
			e.ms = -1;
		}
		step();
		if (t->tape_in != tapeInOld) { tapeInOld = t->tape_in; tapeInEdges++; }
		if (show && tick >= nextShow) {
			nextShow += show * 40000;
			std::string s = display();
			if (s != lastShown) { printf("%8.1f ms  %s\n", ms, s.c_str()); lastShown = s; }
		}
	}
	printf("display: %s  speaker edges: %lu  tape edges: %lu  PC=%04X\n", display().c_str(), spkEdges, tapeEdges, (unsigned)t->rootp->ca80__DOT__a);
	if (getenv("TAPEOUT")) { wavSave(getenv("TAPEOUT")); printf("tape recorded: %s, %.1f s\n", getenv("TAPEOUT"), wavOut.size() / 44100.0); }
	if (tapeInEdges) printf("tape input edges: %lu, tape state %d, progress %d\n", tapeInEdges, (int)t->rootp->ca80__DOT__tape__DOT__state, (int)t->rootp->ca80__DOT__tape_progress);
	png(argv[2]);
	return 0;
}
