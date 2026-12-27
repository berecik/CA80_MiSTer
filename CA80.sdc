derive_pll_clocks
derive_clock_uncertainty

# core specific constraints

# T80: the CPU registers change only on CEN_p/CEN_n (every 5 clocks), so paths inside it have 2 clocks
set_multicycle_path -from {emu|ca80|cpu|*} -to {emu|ca80|cpu|*} -setup 2
set_multicycle_path -from {emu|ca80|cpu|*} -to {emu|ca80|cpu|*} -hold 1
