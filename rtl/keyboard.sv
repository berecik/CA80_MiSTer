// CA80 keyboard: PC keys (PS/2 set 2) to the 24 keys of the CA80. License: GPL-3.0 or later.
// Digits and A-F, G, M as they are; Enter or = is "="; period, comma or Space is "."; F1-F4 (or Z Y X W) are
// the function keys F1-F4 of the new CA80, named Z Y X W on the old one. F5 shows or hides the key panel,
// F6 plays or pauses the tape file, F7 rewinds it.
module keyboard
(
	input             clk, reset,
	input      [10:0] ps2_key,   // [10] toggle, [9] pressed, [8] extended, [7:0] code
	output reg [23:0] keys,      // keys[row * 6 + column] = 1 when pressed (matrix of the new CA80)
	output reg        help,      // toggled by F5
	output reg        tape_play, // pulse: F6
	output reg        tape_rewind // pulse: F7
);
// row 0 = M E C Z D F, row 1 = G A 8 Y 9 B, row 2 = . 6 4 X 5 7, row 3 = = 2 0 W 1 3
reg [5:0] t;   // {valid, key number}
`define K(n) t = {1'b1, 5'd``n}
always @* begin
	t = 0;
	case (ps2_key[8:0])
		'h03A: `K(0);                       // M
		'h024: `K(1);                       // E
		'h021: `K(2);                       // C
		'h005, 'h01A: `K(3);                // F1, Z
		'h023: `K(4);                       // D
		'h02B: `K(5);                       // F
		'h034: `K(6);                       // G
		'h01C: `K(7);                       // A
		'h03E, 'h075: `K(8);                // 8
		'h006, 'h035: `K(9);                // F2, Y
		'h046, 'h07D: `K(10);               // 9
		'h032: `K(11);                      // B
		'h049, 'h041, 'h029, 'h071: `K(12); // period, comma, Space, keypad period
		'h036, 'h074: `K(13);               // 6
		'h025, 'h06B: `K(14);               // 4
		'h004, 'h022: `K(15);               // F3, X
		'h02E, 'h073: `K(16);               // 5
		'h03D, 'h06C: `K(17);               // 7
		'h05A, 'h15A, 'h055: `K(18);        // Enter, keypad Enter, =
		'h01E, 'h072: `K(19);               // 2
		'h045, 'h070: `K(20);               // 0
		'h00C, 'h01D: `K(21);               // F4, W
		'h016, 'h069: `K(22);               // 1
		'h026, 'h07A: `K(23);               // 3
		default: ;
	endcase
end
reg old_toggle;
always @(posedge clk) begin
	old_toggle <= ps2_key[10];
	tape_play   <= 0;
	tape_rewind <= 0;
	if (old_toggle != ps2_key[10]) begin
		if (t[5]) keys[t[4:0]] <= ps2_key[9];
		if (ps2_key[8:0] == 'h003 && ps2_key[9]) help <= ~help;   // F5
		if (ps2_key[8:0] == 'h00B && ps2_key[9]) tape_play   <= 1;   // F6
		if (ps2_key[8:0] == 'h083 && ps2_key[9]) tape_rewind <= 1;   // F7
	end
	if (reset) begin keys <= 0; help <= 0; old_toggle <= ps2_key[10]; end
end
endmodule
