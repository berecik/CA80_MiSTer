// Z80 CTC: four counter/timer channels with the Z80 interrupt daisy chain (channel 0 has the highest priority).
// License: GPL-3.0 or later.
module z80ctc
(
	input            clk,
	input            ce,        // one pulse per CPU clock period
	input            reset,
	input            wr,        // one-clock strobe: write din to channel ch
	input      [1:0] ch,
	input      [7:0] din,
	output     [7:0] dout,      // down counter of channel ch
	input      [3:0] trg,       // CLK/TRG inputs
	output reg [3:0] zc,        // ZC/TO: one-clock pulses
	output           int_n,
	input            intack,    // one-clock strobe at the start of the interrupt acknowledge cycle
	output reg [7:0] vector,
	input            reti       // one-clock strobe: the CPU fetched RETI
);
reg  [7:3] vec_base;
reg  [7:0] ctrl[4];           // control word of each channel
reg  [7:0] tc[4];             // time constant (0 = 256)
reg  [7:0] cnt[4];            // down counter
reg  [7:0] presc[4];
reg  [3:0] tc_next;           // the next write is a time constant
reg  [3:0] running;           // counting (a time constant was loaded after the reset)
reg  [3:0] armed;             // timer mode: waiting for the trigger edge
reg  [3:0] pending, service;
reg  [3:0] trg_old;
reg  [2:0] start_wait[4];    // timer mode: the count starts in T2 of the machine cycle after the write (CA80 single step needs it)

assign dout = cnt[ch];

// channel i asks when it is pending and neither it nor a higher channel is being serviced
wire [3:0] ask = {pending[3] & ~|service[3:0], pending[2] & ~|service[2:0], pending[1] & ~|service[1:0], pending[0] & ~service[0]};
assign int_n = ~|ask;

integer i;
always @(posedge clk) begin
	zc <= 0;
	trg_old <= trg;
	for (i = 0; i < 4; i = i + 1) begin : channel
		reg edge_now, step;
		edge_now = (trg[i] ^ trg_old[i]) && trg[i] == ctrl[i][4];
		step = 0;
		if (running[i]) begin
			if (ctrl[i][6]) step = edge_now;                               // counter mode
			else if (armed[i]) begin
				if (edge_now) begin armed[i] <= 0; presc[i] <= 0; end
			end
			else if (ce && start_wait[i] != 0) start_wait[i] <= start_wait[i] - 1'd1;
			else if (ce) begin                                             // timer mode
				presc[i] <= presc[i] + 1'd1;
				if (ctrl[i][5] ? presc[i] == 8'd255 : presc[i][3:0] == 4'd15) begin presc[i] <= 0; step = 1; end
			end
		end
		if (step) begin
			cnt[i] <= cnt[i] - 1'd1;
			if (cnt[i] == 8'd1) begin
				cnt[i] <= tc[i];
				zc[i] <= 1;
				if (ctrl[i][7]) pending[i] <= 1;
			end
		end
	end

	if (wr) begin
		if (tc_next[ch]) begin
			tc[ch] <= din;
			tc_next[ch] <= 0;
			if (!running[ch]) begin
				running[ch] <= 1;
				cnt[ch] <= din;
				presc[ch] <= 0;
				start_wait[ch] <= 3'd5;
				armed[ch] <= ~ctrl[ch][6] & ctrl[ch][3];
			end
		end
		else if (din[0]) begin
			ctrl[ch] <= din;
			tc_next[ch] <= din[2];
			if (din[1]) running[ch] <= 0;
			if (!din[7]) pending[ch] <= 0;
		end
		else if (ch == 0) vec_base <= din[7:3];
	end

	if (intack) begin
		vector <= {vec_base, 3'b000};
		if      (ask[0]) begin pending[0] <= 0; service[0] <= 1; vector <= {vec_base, 3'b000}; end
		else if (ask[1]) begin pending[1] <= 0; service[1] <= 1; vector <= {vec_base, 3'b010}; end
		else if (ask[2]) begin pending[2] <= 0; service[2] <= 1; vector <= {vec_base, 3'b100}; end
		else if (ask[3]) begin pending[3] <= 0; service[3] <= 1; vector <= {vec_base, 3'b110}; end
	end
	if (reti) begin
		if      (service[0]) service[0] <= 0;
		else if (service[1]) service[1] <= 0;
		else if (service[2]) service[2] <= 0;
		else if (service[3]) service[3] <= 0;
	end

	if (reset) begin
		for (i = 0; i < 4; i = i + 1) begin ctrl[i] <= 0; tc[i] <= 0; cnt[i] <= 0; presc[i] <= 0; start_wait[i] <= 0; end
		{tc_next, running, armed, pending, service} <= 0;
		vec_base <= 0;
	end
end
endmodule
