// CA80 tape input. License: GPL-3.0 or later.
//
// The CA80 records a tone gated by PC4 and reads the detected tone on PA7. Here the tone comes from
//  - a WAV file mounted from the SD card and played in real time (PCM, 8 to 32 bits, any rate, first channel), or
//  - the ADC input of the MiSTer (a real tape recorder).
// A tone detector (signal above a threshold holds the output for 0.2 ms) makes the logic level for PA7.
// The file is read in blocks of 4096 bytes into two buffers: one is played while the next is fetched.
module tape #(parameter CLK = 40000000)
(
	input             clk,

	input             img_mounted,   // pulse: a file was chosen (img_size = 0: removed)
	input      [31:0] img_size,
	output     [31:0] sd_lba,        // block number, blocks of 4096 bytes
	output reg        sd_rd = 0,
	input             sd_ack,
	input      [11:0] sd_buff_addr,
	input       [7:0] sd_buff_dout,
	input             sd_buff_wr,

	input             play_toggle,   // pulse: play / pause (at the end: play again from the start)
	input             rewind,        // pulse: back to the start, paused
	input             adc_on,        // 1 = listen to the ADC instead of the file
	input             adc_in,        // comparator output of the ADC input

	output            tape_in,       // to PA7: 1 = tone
	output            loaded,        // a file is mounted
	output reg        playing = 0,
	output            error,         // not a WAV file
	output reg  [5:0] progress = 0   // position in the file, 0-63
);
localparam IDLE = 0, RIFF = 1, CHUNK = 2, DECIDE = 3, FMT = 4, SKIP = 5, DATA = 6, DONE = 7, BAD = 8;
reg  [3:0] state /*verilator public_flat_rd*/ = IDLE;
reg [31:0] size = 0, pos = 0;
assign loaded = state != IDLE;
assign error  = state == BAD;

// ------------------------------------------------------------------ block buffers
reg  [7:0] buffer[0:8191];
reg [19:0] tag[2];
reg  [1:0] have = 0;
reg [19:0] req_blk;
reg        busy = 0, stale = 0, ack_old = 0;
wire [19:0] blk    = pos[31:12];
wire [19:0] nxt    = blk + 1'd1;
wire        cur_ok = have[blk[0]] && tag[blk[0]] == blk;
wire        nxt_ok = have[nxt[0]] && tag[nxt[0]] == nxt;
wire        fetching = state != IDLE && state != DONE && state != BAD;
assign sd_lba = {12'd0, req_blk};

reg  [7:0] q;
reg [31:0] pos_q;
always @(posedge clk) begin
	if (sd_ack && sd_buff_wr) buffer[{req_blk[0], sd_buff_addr}] <= sd_buff_dout;
	q     <= buffer[pos[12:0]];
	pos_q <= pos;
end
wire q_ok = cur_ok && pos_q == pos && pos < size;   // q is the byte at pos

// ------------------------------------------------------------------ WAV reader
reg  [4:0] cnt;
reg [31:0] id, csize, left;
reg [23:0] rate;
reg  [7:0] align, bits, fcnt;
reg [26:0] acc;
reg        due, autoplay;
reg  [7:0] sample;
reg        sample_stb;
reg [25:0] seg_len, seg_cnt;
wire [2:0] top  = bits[5:3] - 1'd1;                   // the most significant byte of a sample
wire       want = (state == RIFF || state == CHUNK || state == FMT) || (state == DATA && (due || fcnt != 0));
wire       take = want && q_ok;
wire [27:0] acc_next = acc + rate;

always @(posedge clk) begin
	ack_old    <= sd_ack;
	sample_stb <= 0;

	// fetch the block under pos, then the one after it
	if (!busy && fetching) begin
		if (!cur_ok && pos < size)                  begin req_blk <= blk; have[blk[0]] <= 0; sd_rd <= 1; busy <= 1; stale <= 0; end
		else if (!nxt_ok && {nxt, 12'd0} < size)    begin req_blk <= nxt; have[nxt[0]] <= 0; sd_rd <= 1; busy <= 1; stale <= 0; end
	end
	if (sd_ack) sd_rd <= 0;
	if (busy && ack_old && !sd_ack) begin
		busy <= 0;
		if (!stale) begin have[req_blk[0]] <= 1; tag[req_blk[0]] <= req_blk; end
	end

	if (take) begin
		pos <= pos + 1'd1;
		if (seg_cnt + 1'd1 >= seg_len) begin seg_cnt <= 0; if (~&progress) progress <= progress + 1'd1; end
		else seg_cnt <= seg_cnt + 1'd1;
	end

	case (state)
		RIFF: if (take) begin                           // "RIFF", size, "WAVE"
			id  <= {id[23:0], q};
			cnt <= cnt + 1'd1;
			if (cnt == 3 && {id[23:0], q} != "RIFF") state <= BAD;
			if (cnt == 11) begin cnt <= 0; state <= CHUNK; end
		end
		CHUNK: begin                                    // chunk name, chunk size
			if (take) begin
				if (cnt < 4) id <= {id[23:0], q}; else csize <= {q, csize[31:8]};
				cnt <= cnt + 1'd1;
				if (cnt == 7) begin cnt <= 0; state <= DECIDE; end
			end
			else if (pos >= size) state <= BAD;           // no data chunk
		end
		DECIDE: begin
			if (id == "fmt " && csize >= 16) state <= FMT;
			else if (id == "data") begin
				left  <= csize < size - pos ? csize : size - pos;
				state <= DATA;
				if (align == 0 || bits < 8 || rate == 0) state <= BAD;
				playing <= autoplay; autoplay <= 0;
				acc <= 0; due <= 0; fcnt <= 0;
			end
			else state <= SKIP;
		end
		FMT: if (take) begin                            // format, channels, rate (4), bytes per second (4), bytes per frame (2), bits (2)
			cnt <= cnt + 1'd1;
			case (cnt)
				4: rate[7:0]   <= q;
				5: rate[15:8]  <= q;
				6: rate[23:16] <= q;
				12: align <= q;
				14: bits  <= q;
				default: ;
			endcase
			if (cnt == 15) begin cnt <= 0; csize <= csize - 32'd16; state <= SKIP; end
		end
		SKIP: begin pos <= pos + csize + csize[0]; state <= CHUNK; end   // chunks are padded to an even size
		DATA: begin
			if (playing) begin
				if (acc_next >= CLK) begin acc <= acc_next - CLK; due <= 1; end
				else acc <= acc_next[26:0];
			end
			if (take) begin
				if (fcnt[2:0] == top && fcnt < 8) begin sample <= q; sample_stb <= 1; end
				fcnt <= fcnt + 1'd1;
				if (fcnt + 1'd1 == align) begin
					fcnt <= 0; due <= 0;
					left <= left - align;
					if (left < {align, 1'b0}) begin state <= DONE; playing <= 0; end
				end
			end
			if (play_toggle) playing <= ~playing;
		end
		default: ;
	endcase

	// start again: a new file, rewind, or play at the end
	if (img_mounted || (rewind && loaded) || (play_toggle && state == DONE)) begin
		if (img_mounted) begin
			size    <= img_size;
			seg_len <= |img_size[31:6] ? img_size[31:6] : 26'd1;
			have    <= 0; stale <= 1;
		end
		pos <= 0; cnt <= 0; progress <= 0; seg_cnt <= 0; playing <= 0; due <= 0; fcnt <= 0;
		autoplay <= play_toggle && !img_mounted;
		state <= (img_mounted && img_size == 0) ? IDLE : RIFF;
	end
end

// ------------------------------------------------------------------ tone detector
// 8-bit samples are unsigned, longer ones signed: the distance from silence, 0-127
wire [6:0] level    = bits == 8 ? (sample[7] ? sample[6:0] : ~sample[6:0]) : (sample[7] ? ~sample[6:0] : sample[6:0]);
wire       file_act = sample_stb && level > 12;
reg        adc_old;
reg [12:0] hold = 0;
always @(posedge clk) begin
	adc_old <= adc_in;
	if (adc_on ? adc_old != adc_in : file_act) hold <= 13'd8000;   // 0.2 ms
	else if (hold != 0) hold <= hold - 1'd1;
end
assign tape_in = hold != 0;
endmodule
