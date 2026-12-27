// Video output: a 640x360 picture (x3 = 1920x1080) with the 8-digit display at the top and a key panel below it.
// 832 x 400 pixels at 20 MHz: 24.04 kHz, 60.1 Hz. License: GPL-3.0 or later.
// Between them a thin bar shows the tape: position in the file, bright while it plays, red when the file is not WAV.
// The panel is 80x10 characters of 8x16; tools/make_help.py makes help_text.hex (colour[9:7], character[6:0])
// and help_font.hex.
module video
(
	input             clk,
	output reg        ce_pix = 0,
	input      [63:0] segments,     // digit * 8 + segment; digit 0 is the right one; segments A-G, bit 7 = dot; 1 = lit
	input             help,         // show the key panel
	input             red,          // red LED instead of green VFD
	input             tape_loaded,  // tape bar under the display: shown when a file is mounted
	input             tape_playing,
	input             tape_error,
	input       [5:0] tape_progress,
	output reg  [7:0] r, g, b,
	output reg        hblank, vblank, hsync, vsync
);
localparam DIG_LEFT = 32, DIG_TOP = 36, DIG_W = 72, DIG_H = 120, HELP_TOP = 196;

reg [9:0] h = 0;
reg [8:0] v = 0;
always @(posedge clk) ce_pix <= ~ce_pix;

// ---------------------------------------------------------------- digits
reg [6:0] cx;       // column inside the digit pos, 0-71
reg [2:0] pos;     // 0 = the left digit
wire [8:0] cy9 = v - 9'd36;   // DIG_TOP
wire [7:0] cy  = cy9[7:0];
wire in_digits = h >= DIG_LEFT && h < DIG_LEFT + 8 * DIG_W && v >= DIG_TOP && v < DIG_TOP + DIG_H;

function automatic [7:0] apart(input [7:0] p, input [7:0] q);
	apart = p > q ? p - q : q - p;
endfunction
// a segment is a bar with pointed ends: half thickness 5; horizontal ones reach 20, vertical ones 25 from the centre
wire [7:0] xm = apart({1'b0, cx}, 8'd30), xl = apart({1'b0, cx}, 8'd8), xr = apart({1'b0, cx}, 8'd52), xd = apart({1'b0, cx}, 8'd64);
wire [7:0] ya = apart(cy, 8'd6), yg = apart(cy, 8'd60), yd = apart(cy, 8'd114), yu = apart(cy, 8'd33), yl = apart(cy, 8'd87);
wire [7:0] shape;
assign shape[0] = ya <= 5 && xm + ya <= 20;   // A top
assign shape[1] = xr <= 5 && xr + yu <= 25;   // B upper right
assign shape[2] = xr <= 5 && xr + yl <= 25;   // C lower right
assign shape[3] = yd <= 5 && xm + yd <= 20;   // D bottom
assign shape[4] = xl <= 5 && xl + yl <= 25;   // E lower left
assign shape[5] = xl <= 5 && xl + yu <= 25;   // F upper left
assign shape[6] = yg <= 5 && xm + yg <= 20;   // G middle
assign shape[7] = xd <= 4 && yd <= 4 && xd + yd <= 6;   // dot
wire [2:0] digit = ~pos;
wire [7:0] lit = shape & segments[{digit, 3'd0} +: 8];

// ---------------------------------------------------------------- key panel: the character of the next column is fetched in advance
reg [9:0] text[0:2047];
reg [7:0] font[0:2047];
initial begin
	$readmemh("rtl/help_text.hex", text);
	$readmemh("rtl/help_font.hex", font);
end
wire [8:0] help_y9 = v - 9'd196;  // HELP_TOP
wire [7:0] help_y  = help_y9[7:0];
wire       in_help = h < 640 && v >= HELP_TOP && v < HELP_TOP + 160;
wire [6:0] column  = h >= 640 ? 7'd0 : h[9:3] + 7'd1;
reg  [9:0] char_q;
reg  [7:0] glyph, glyph_row;
reg  [2:0] ink, ink_next;
reg        help_q;
always @(posedge clk) begin
	char_q   <= text[{help_y[7:4], column}];
	glyph    <= font[{char_q[6:0], help_y[3:0]}];
	ink_next <= char_q[9:7];
end

wire [9:0] bar_x    = h - 10'd64;
wire [5:0] bar_step = bar_x[8:3];

always @(posedge clk) if (ce_pix) begin
	h <= h + 1'd1;
	if (h == 831) begin
		h <= 0;
		v <= v == 399 ? 9'd0 : v + 1'd1;
		if (v == 399) help_q <= help;    // changes only between frames
	end
	if (h == DIG_LEFT - 1) begin cx <= 0; pos <= 0; end
	else if (cx == DIG_W - 1) begin cx <= 0; pos <= pos + 1'd1; end
	else cx <= cx + 1'd1;
	if (h >= 640 || h[2:0] == 7) begin glyph_row <= glyph; ink <= ink_next; end

	hblank <= h >= 640;
	vblank <= v >= 360;
	hsync  <= h >= 688 && h < 752;
	vsync  <= v >= 370 && v < 374;
	{r, g, b} <= 24'h202428;                                         // case
	if (h >= 16 && h < 624 && v >= 20 && v < 172) begin              // display window
		{r, g, b} <= red ? 24'h140404 : 24'h04120E;
		if (in_digits && shape != 0) begin
			if (lit != 0) {r, g, b} <= red ? 24'hFF3018 : 24'h50FFD0;
			else          {r, g, b} <= red ? 24'h2C0A08 : 24'h0A261E;  // unlit segment
		end
	end
	else if (tape_loaded && h >= 64 && h < 576 && v >= 178 && v < 186) begin   // tape: 64 steps of 8 pixels
		if (tape_error)                        {r, g, b} <= 24'hC03020;
		else if (bar_step == tape_progress)    {r, g, b} <= tape_playing ? 24'hFFFFFF : 24'hB0B0B0;
		else if (bar_step < tape_progress)     {r, g, b} <= tape_playing ? 24'h40C060 : 24'h707870;
		else                                   {r, g, b} <= 24'h3C4248;
		if (h[2:0] == 7 || v == 178 || v == 185) {r, g, b} <= 24'h202428;
	end
	else if (in_help && help_q && glyph_row[~h[2:0]]) case (ink)
		1: {r, g, b} <= 24'hFFE040;
		2: {r, g, b} <= 24'h60FF60;
		3: {r, g, b} <= 24'hFF8070;
		4: {r, g, b} <= 24'h60E0FF;
		5: {r, g, b} <= 24'h909090;
		default: {r, g, b} <= 24'hE0E0E0;
	endcase
end
endmodule
