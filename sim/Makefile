RTL = ../rtl/ca80.sv ../rtl/z80ctc.sv ../rtl/video.sv ../rtl/tape.sv
VFLAGS = --cc --exe --build -j 8 -O3 --x-assign fast --x-initial fast -Wno-fatal -Wno-lint -Wno-style -CFLAGS "-O3 -march=native -std=c++20" -LDFLAGS "-lz" --top-module ca80
obj_dir/test_ca80: $(RTL) gen/t80pa.v test_ca80.cpp ../rtl/help_text.hex ../rtl/help_font.hex
	ln -sfn ../rtl rtl
	verilator $(VFLAGS) -Mdir obj_dir -o test_ca80 $(RTL) gen/t80pa.v test_ca80.cpp
gen/t80pa.v:
	./gen_t80.sh
clean:
	rm -rf obj_dir
