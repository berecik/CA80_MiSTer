// CA80 (MIK, Stanislaw Gardynik): the computer itself. License: GPL-3.0 or later.
//
// Z80 at 4 MHz. Memory: four 16 KB sockets U9-U12; U9 (0000-3FFF) holds the monitor ROM, U12 (C000-FFFF) RAM.
// Ports: F0-F3 system 8255 (PA in: keyboard and tape, PB out: segments, PC out: digit, key lines, tape),
//        F8-FB Z80 CTC, E0-E3 user 8255, EC sound pulse, FC clears the INT flip-flop (not fitted here).
// NMI every 2 ms (500 Hz): the monitor uses it to multiplex the display, to watch the M key and for its clock.
module ca80
(
	input         clk,             // 40 MHz
	input         reset,

	// settings
	input         old_keyboard,    // 0 = new CA80 (MIK290): 4 x 6 matrix; 1 = old CA80 (MIK90): 10 lines x 3
	input         nmi_from_ctc,    // 0 = own 500 Hz divider; 1 = CTC channel 1 output divided by 2 (MIK290 wiring)
	input         ram_low,         // 1 = RAM also in U10 and U11 (4000-BFFF), where no ROM was loaded
	input         help,            // show the key panel
	input         red,             // red LED display instead of the green VFD

	// files: index 0 = ROM image from address 0000 (up to 48 KB), 1 = Intel HEX into RAM, 2 = binary at C000
	input         ioctl_download,
	input         ioctl_wr,
	input   [7:0] ioctl_index,
	input  [15:0] ioctl_addr,
	input   [7:0] ioctl_dout,

	input  [23:0] keys,            // keys[row * 6 + column] of the new matrix, 1 = pressed
	// tape: a WAV file on the SD card (blocks of 4096 bytes) or the ADC input
	input         img_mounted,
	input  [31:0] img_size,
	output [31:0] sd_lba,
	output        sd_rd,
	input         sd_ack,
	input  [11:0] sd_buff_addr,
	input   [7:0] sd_buff_dout,
	input         sd_buff_wr,
	input         tape_play,       // pulse: play / pause
	input         tape_rewind,     // pulse
	input         adc_on,          // tape input from the ADC instead of the file
	input         adc_in,
	output        tape_in /*verilator public_flat_rd*/,
	output        tape_out /*verilator public_flat_rd*/,
	output reg    speaker,

	output        ce_pix,
	output  [7:0] r, g, b,
	output        hblank, vblank, hsync, vsync
);

// ---------------------------------------------------------------------------------------------- clock phases
reg [3:0] ph = 0;                  // 10 clocks = one CPU clock period
always @(posedge clk) ph <= ph == 9 ? 4'd0 : ph + 1'd1;
wire ce_cpu = ph == 9;

// ---------------------------------------------------------------------------------------------- CPU
wire        m1_n /*verilator public_flat_rd*/, mreq_n /*verilator public_flat_rd*/, iorq_n, rd_n /*verilator public_flat_rd*/, wr_n, int_n;
wire [15:0] a /*verilator public_flat_rd*/;
wire  [7:0] cpu_do /*verilator public_flat_rd*/;
reg   [7:0] cpu_di;
wire [211:0] cpu_regs /*verilator public_flat_rd*/;
reg         nmi_ff = 1;

T80pa cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(ph == 9), .CEN_n(ph == 4),
	.WAIT_n(1'b1), .INT_n(int_n), .NMI_n(nmi_ff), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n), .RFSH_n(),
	.HALT_n(), .BUSAK_n(), .OUT0(1'b0), .A(a), .DI(cpu_di), .DO(cpu_do),
	.REG(cpu_regs), .DIRSet(1'b0), .DIR(212'd0)
);

wire io     = ~iorq_n & m1_n;
wire io_wr  = io & ~wr_n;
wire intack = ~iorq_n & ~m1_n;
wire mem_wr = ~mreq_n & ~wr_n;
wire fetch  = ~m1_n & ~mreq_n & ~rd_n;
reg  io_wr_old, intack_old, mem_wr_old, fetch_old;
always @(posedge clk) begin
	io_wr_old  <= io_wr;
	intack_old <= intack;
	mem_wr_old <= mem_wr;
	fetch_old  <= fetch;
end
wire io_wr_stb  = io_wr & ~io_wr_old;
wire intack_stb = intack & ~intack_old;

// ---------------------------------------------------------------------------------------------- file loading
wire rom_load = ioctl_download && ioctl_index[5:0] == 0;
wire hex_load = ioctl_download && ioctl_index[5:0] == 1;
wire bin_load = ioctl_download && ioctl_index[5:0] == 2;

// which 16 KB sockets hold ROM: U9 always, U10 and U11 when the ROM image reaches them
reg [2:1] rom_socket = 0;
always @(posedge clk) if (rom_load && ioctl_wr) begin
	if (ioctl_addr == 0) rom_socket <= 0;
	if (ioctl_addr[15:14] == 1) rom_socket[1] <= 1;
	if (ioctl_addr[15:14] == 2) rom_socket[2] <= 1;
end

// Intel HEX: ":LLAAAATT" + data + checksum; only data records (type 00) are used
reg  [3:0] hex_state;   // 0 = wait for ':', 1 = length, 2-3 = address, 4 = type, 5 = data, 6 = rest of the line
reg        hex_low;     // the low digit of a byte comes next
reg  [3:0] hex_high;
reg  [7:0] hex_left, hex_byte;
reg [15:0] hex_addr;
reg        hex_wr;
wire       hex_digit = (ioctl_dout >= "0" && ioctl_dout <= "9") || (ioctl_dout >= "A" && ioctl_dout <= "F") || (ioctl_dout >= "a" && ioctl_dout <= "f");
wire [3:0] hex_value = ioctl_dout[6] ? ioctl_dout[3:0] + 4'd9 : ioctl_dout[3:0];
wire [7:0] hex_full  = {hex_high, hex_value};
always @(posedge clk) begin
	hex_wr <= 0;
	if (hex_wr) hex_addr <= hex_addr + 1'd1;
	if (!hex_load) begin hex_state <= 0; hex_low <= 0; end
	else if (ioctl_wr) begin
		if (ioctl_dout == ":") begin hex_state <= 1; hex_low <= 0; end
		else if (hex_state != 0 && hex_state != 6 && hex_digit) begin
			hex_low <= ~hex_low;
			if (!hex_low) hex_high <= hex_value;
			else case (hex_state)
				1: begin hex_left <= hex_full; hex_state <= 2; end
				2: begin hex_addr[15:8] <= hex_full; hex_state <= 3; end
				3: begin hex_addr[7:0] <= hex_full; hex_state <= 4; end
				4: hex_state <= (hex_full == 0 && hex_left != 0) ? 4'd5 : 4'd6;
				5: begin
					hex_byte <= hex_full;
					hex_wr <= 1;
					hex_left <= hex_left - 1'd1;
					if (hex_left == 1) hex_state <= 6;
				end
				default: ;
			endcase
		end
	end
end

wire        load_wr   = hex_wr | (bin_load & ioctl_wr & ~|ioctl_addr[15:14]);
wire [15:0] load_addr = hex_wr ? hex_addr : {2'b11, ioctl_addr[13:0]};
wire  [7:0] load_data = hex_wr ? hex_byte : ioctl_dout;

// ---------------------------------------------------------------------------------------------- memory
reg [7:0] rom[0:49151];
reg [7:0] ram[0:65535];
reg [7:0] rom_q, ram_q;

wire is_rom = a[15:14] == 0 || (a[15:14] == 1 && rom_socket[1]) || (a[15:14] == 2 && rom_socket[2]);
wire is_ram = a[15:14] == 3 || (ram_low && !is_rom);

always @(posedge clk) begin
	if (rom_load && ioctl_wr && ioctl_addr[15:14] != 3) rom[ioctl_addr] <= ioctl_dout;
	rom_q <= rom[a];
end

// a loaded byte goes first; a CPU write waits for the next clock
reg        cpu_wr_wait;
reg [15:0] cpu_wr_addr;
reg  [7:0] cpu_wr_data;
always @(posedge clk) begin
	if (mem_wr && !mem_wr_old && is_ram) begin cpu_wr_wait <= 1; cpu_wr_addr <= a; cpu_wr_data <= cpu_do; end
	if (load_wr) ram[load_addr] <= load_data;
	else if (cpu_wr_wait) begin ram[cpu_wr_addr] <= cpu_wr_data; cpu_wr_wait <= 0; end
	ram_q <= ram[a];
end

// ---------------------------------------------------------------------------------------------- system 8255 (F0-F3)
reg [7:0] sys_pb, sys_pc;
reg       sys_set;        // the mode word was written: PB and PC drive their pins
wire [7:0] pb_pins = sys_set ? sys_pb : 8'hFF;
wire [7:0] pc_pins = sys_set ? sys_pc : 8'hFF;

// new keyboard: PC0-PC3 low selects a row of 6 keys, read on PA1-PA6 (low = pressed); PA0 = 0: no MSID emulator
wire [5:0] new_cols = ~((pc_pins[0] ? 6'd0 : keys[5:0]) | (pc_pins[1] ? 6'd0 : keys[11:6]) | (pc_pins[2] ? 6'd0 : keys[17:12]) | (pc_pins[3] ? 6'd0 : keys[23:18]));
// old keyboard: PC0-PC3 is the number of one of 10 lines, each with 2 or 3 keys read on PA4-PA6
// key numbers in "keys": row 0 = M E C Z D F, row 1 = G A 8 Y 9 B, row 2 = . 6 4 X 5 7, row 3 = = 2 0 W 1 3
reg [2:0] old_cols;
always @* case (pc_pins[3:0])
	4'd0:    old_cols = {keys[18], keys[23], keys[19]};  // = 3 2
	4'd1:    old_cols = {keys[22], keys[12], keys[15]};  // 1 . X
	4'd2:    old_cols = {keys[20], keys[17], keys[14]};  // 0 7 4
	4'd3:    old_cols = {keys[21], keys[13], keys[16]};  // W 6 5
	4'd4:    old_cols = {1'b0,     keys[6],  keys[9]};   //   G Y
	4'd5:    old_cols = {1'b0,     keys[7],  keys[10]};  //   A 9
	4'd6:    old_cols = {1'b0,     keys[5],  keys[2]};   //   F C
	4'd7:    old_cols = {1'b0,     keys[1],  keys[4]};   //   E D
	4'd8:    old_cols = {1'b0,     keys[0],  keys[3]};   //   M Z
	4'd9:    old_cols = {1'b0,     keys[11], keys[8]};   //   B 8
	default: old_cols = 0;
endcase
wire [7:0] sys_pa = old_keyboard ? {tape_in, ~old_cols, 4'b0000} : {tape_in, new_cols, 1'b0};
assign tape_out = sys_set & sys_pc[4];

// ---------------------------------------------------------------------------------------------- user 8255 (E0-E3)
// nothing is connected: outputs are kept, inputs read as 1
reg [7:0] usr_out[3];
reg [7:0] usr_mode;
wire [7:0] usr_pa = usr_mode[4] ? 8'hFF : usr_out[0];
wire [7:0] usr_pb = usr_mode[1] ? 8'hFF : usr_out[1];
wire [7:0] usr_pc = {usr_mode[3] ? 4'hF : usr_out[2][7:4], usr_mode[0] ? 4'hF : usr_out[2][3:0]};

// ---------------------------------------------------------------------------------------------- CTC (F8-FB)
wire [7:0] ctc_dout, ctc_vector;
wire [3:0] ctc_zc;
reg  [7:0] fetch_q;
reg        ed_seen, reti;
always @(posedge clk) begin   // RETI = ED 4D in two opcode fetches
	reti <= 0;
	if (fetch) fetch_q <= cpu_di;
	if (fetch_old && !fetch) begin
		ed_seen <= fetch_q == 8'hED && !ed_seen;
		if (ed_seen && fetch_q == 8'h4D) reti <= 1;
	end
	if (reset) ed_seen <= 0;
end
z80ctc ctc
(
	.clk(clk), .ce(ce_cpu), .reset(reset),
	.wr(io_wr_stb && a[7:2] == 6'b111110), .ch(a[1:0]), .din(cpu_do), .dout(ctc_dout),
	.trg(4'b0000), .zc(ctc_zc),
	.int_n(int_n), .intack(intack_stb), .vector(ctc_vector), .reti(reti)
);

// ---------------------------------------------------------------------------------------------- port writes, sound
reg [11:0] beep;            // the sound generator answers each write to EC with a 1 ms pulse
always @(posedge clk) begin
	if (ce_cpu && beep != 0) beep <= beep - 1'd1;
	speaker <= beep != 0;
	if (io_wr_stb) casez (a[7:0])
		8'hF1: sys_pb <= cpu_do;
		8'hF2: sys_pc <= cpu_do;
		8'hF3: if (cpu_do[7]) begin sys_set <= 1; sys_pb <= 0; sys_pc <= 0; end
		       else sys_pc[cpu_do[3:1]] <= cpu_do[0];
		8'hE0, 8'hE1, 8'hE2: usr_out[a[1:0]] <= cpu_do;
		8'hE3: if (cpu_do[7]) begin usr_mode <= cpu_do; usr_out[0] <= 0; usr_out[1] <= 0; usr_out[2] <= 0; end
		       else usr_out[2][cpu_do[3:1]] <= cpu_do[0];
		8'hEC: beep <= 12'd4000;
		default: ;
	endcase
	if (reset) begin
		sys_set <= 0; sys_pb <= 0; sys_pc <= 0;
		usr_mode <= 8'h9B; usr_out[0] <= 0; usr_out[1] <= 0; usr_out[2] <= 0;
		beep <= 0;
	end
end

// ---------------------------------------------------------------------------------------------- CPU data input
always @* begin
	cpu_di = 8'hFF;
	if (intack) cpu_di = ctc_vector;
	else if (~iorq_n) casez (a[7:0])
		8'hF0: cpu_di = sys_pa;
		8'hF1: cpu_di = sys_pb;
		8'hF2: cpu_di = sys_pc;
		8'hE0: cpu_di = usr_pa;
		8'hE1: cpu_di = usr_pb;
		8'hE2: cpu_di = usr_pc;
		8'b111110??: cpu_di = ctc_dout;
		default: ;
	endcase
	else if (is_rom) cpu_di = rom_q;
	else if (is_ram) cpu_di = ram_q;
end

// ---------------------------------------------------------------------------------------------- NMI
reg [11:0] nmi_cnt = 0;
reg        nmi_fall;
always @(posedge clk) begin
	nmi_fall <= 0;
	if (nmi_from_ctc) begin
		if (ctc_zc[1]) begin nmi_ff <= ~nmi_ff; nmi_fall <= nmi_ff; end
	end
	else if (ce_cpu) begin
		nmi_cnt <= nmi_cnt + 1'd1;
		if (nmi_cnt == 3999) begin nmi_cnt <= 0; nmi_ff <= ~nmi_ff; nmi_fall <= nmi_ff; end
	end
end

// ---------------------------------------------------------------------------------------------- display
// PC5-PC7 choose one of 8 digits (0 = the right one), PB drives its segments (low = lit).
// The state is stable between two NMIs, so it is sampled just before each NMI; a digit that was not
// chosen for 64 ms goes dark.
reg [7:0] seg[8];
reg [4:0] age[8];
integer d;
always @(posedge clk) begin
	if (nmi_fall) begin
		for (d = 0; d < 8; d = d + 1) begin
			if (age[d] != 31) age[d] <= age[d] + 1'd1;
			else seg[d] <= 0;
		end
		seg[pc_pins[7:5]] <= ~pb_pins;
		age[pc_pins[7:5]] <= 0;
	end
	if (reset) for (d = 0; d < 8; d = d + 1) begin seg[d] <= 0; age[d] <= 0; end
end
wire [63:0] segments /*verilator public_flat_rd*/ = {seg[7], seg[6], seg[5], seg[4], seg[3], seg[2], seg[1], seg[0]};

// ---------------------------------------------------------------------------------------------- tape input
wire       tape_loaded, tape_playing, tape_error;
wire [5:0] tape_progress /*verilator public_flat_rd*/;
tape tape
(
	.clk(clk),
	.img_mounted(img_mounted), .img_size(img_size), .sd_lba(sd_lba), .sd_rd(sd_rd), .sd_ack(sd_ack),
	.sd_buff_addr(sd_buff_addr), .sd_buff_dout(sd_buff_dout), .sd_buff_wr(sd_buff_wr),
	.play_toggle(tape_play), .rewind(tape_rewind), .adc_on(adc_on), .adc_in(adc_in),
	.tape_in(tape_in), .loaded(tape_loaded), .playing(tape_playing), .error(tape_error), .progress(tape_progress)
);

video video
(
	.clk(clk), .ce_pix(ce_pix), .segments(segments), .help(help), .red(red),
	.tape_loaded(tape_loaded), .tape_playing(tape_playing), .tape_error(tape_error), .tape_progress(tape_progress),
	.r(r), .g(g), .b(b), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);
endmodule
