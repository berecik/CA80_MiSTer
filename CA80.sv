// CA80 (MIK, Stanislaw Gardynik) for MiSTer FPGA. License: GPL-3.0 or later.
module emu
(
	`include "sys/emu_ports.vh"
);
assign ADC_BUS  = 'Z;
assign USER_OUT = '1;
assign {UART_RTS, UART_TXD, UART_DTR} = 0;
assign {SD_SCK, SD_MOSI, SD_CS} = 'Z;
assign {SDRAM_DQ, SDRAM_A, SDRAM_BA, SDRAM_CLK, SDRAM_CKE, SDRAM_DQML, SDRAM_DQMH, SDRAM_nWE, SDRAM_nCAS, SDRAM_nRAS, SDRAM_nCS} = 'Z;
assign {DDRAM_CLK, DDRAM_BURSTCNT, DDRAM_ADDR, DDRAM_DIN, DDRAM_BE, DDRAM_RD, DDRAM_WE} = '0;
assign {VGA_F1, VGA_SCALER, VGA_DISABLE, HDMI_FREEZE, HDMI_BLACKOUT, HDMI_BOB_DEINT} = '0;
assign VGA_SL = 0;
assign {LED_DISK, LED_POWER, BUTTONS} = '0;
assign LED_USER = ioctl_download;

`include "build_id.v"
localparam CONF_STR = {
	"CA80;;",
	"-;",
	"F1,HEX,Load program (Intel HEX);",
	"F2,BIN,Load binary at C000;",
	"F0,ROM,Load ROM;",
	"-;",
	"O[1],Keyboard,New CA80 (MIK290),Old CA80 (MIK90);",
	"O[2],RAM,C000-FFFF and free sockets,C000-FFFF only;",
	"O[3],NMI,500 Hz divider,CTC channel 1;",
	"O[4],Display,Green,Red;",
	"O[5],Key panel (F5),On,Off;",
	"-;",
	"R[0],Reset;",
	"V,v",`BUILD_DATE
};

wire         clk_sys, pll_locked, ioctl_download, ioctl_wr;
wire   [1:0] buttons;
wire [127:0] status;
wire  [10:0] ps2_key;
wire  [15:0] ioctl_index;
wire  [26:0] ioctl_addr;
wire   [7:0] ioctl_dout;

hps_io #(.CONF_STR(CONF_STR)) hps_io
(
	.clk_sys(clk_sys), .HPS_BUS(HPS_BUS), .EXT_BUS(), .gamma_bus(),
	.buttons(buttons), .status(status), .status_menumask(16'd0),
	.ioctl_download(ioctl_download), .ioctl_wr(ioctl_wr), .ioctl_index(ioctl_index), .ioctl_addr(ioctl_addr), .ioctl_dout(ioctl_dout), .ioctl_wait(1'b0),
	.ps2_key(ps2_key)
);

pll pll(.refclk(CLK_50M), .rst(1'b0), .outclk_0(clk_sys), .locked(pll_locked));  // 40 MHz

wire rom_load = ioctl_download && !ioctl_index[5:0];
wire reset = RESET | status[0] | buttons[1] | rom_load | ~pll_locked;

wire [23:0] keys;
wire        help;
keyboard keyboard(.clk(clk_sys), .reset(~pll_locked), .ps2_key(ps2_key), .keys(keys), .help(help));

wire [7:0] r, g, b;
wire hblank, vblank, hsync, vsync, speaker, tape_out, ce_pix;
ca80 ca80
(
	.clk(clk_sys), .reset(reset),
	.old_keyboard(status[1]), .ram_low(~status[2]), .nmi_from_ctc(status[3]), .red(status[4]), .help(help ^ ~status[5]),
	.ioctl_download(ioctl_download), .ioctl_wr(ioctl_wr & ~|ioctl_addr[26:16]), .ioctl_index(ioctl_index[7:0]), .ioctl_addr(ioctl_addr[15:0]), .ioctl_dout(ioctl_dout),
	.keys(keys), .tape_in(1'b0), .tape_out(tape_out), .speaker(speaker),
	.ce_pix(ce_pix), .r(r), .g(g), .b(b), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);

// tape output as on the real computer: a 3.5 kHz tone while the output is high
reg [12:0] tone_cnt;
reg        tone;
always @(posedge clk_sys) begin
	tone_cnt <= tone_cnt + 1'd1;
	if (tone_cnt == 5713) begin tone_cnt <= 0; tone <= ~tone; end
end

assign AUDIO_S   = 0;
assign AUDIO_MIX = 3;
assign AUDIO_L   = {1'b0, speaker, tape_out & tone, 13'd0};
assign AUDIO_R   = AUDIO_L;

// 640x360 picture, 16:9
assign CLK_VIDEO = clk_sys;
assign CE_PIXEL  = ce_pix;
assign VIDEO_ARX = 13'd16;
assign VIDEO_ARY = 13'd9;
assign {VGA_R, VGA_G, VGA_B} = {r, g, b};
assign VGA_HS = hsync;
assign VGA_VS = vsync;
assign VGA_DE = ~(hblank | vblank);
endmodule
