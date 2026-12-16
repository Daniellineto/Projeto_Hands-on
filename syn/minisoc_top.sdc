# ==============================================================================
# File: syn/minisoc_top.sdc
# Description: Synopsys Design Constraints (SDC) for MiniSoC AES v1.0 Top-Level
#              (Week 8 - Initial Synthesis)
#              - Library time unit: 1 ns (saed32rvt_tt1p05v25c)
#              - Clocks:
#                  * clk      : 2.000 GHz (T = 0.50 ns) - Always-on reference/SPI
#                  * sys_clk  :   500 MHz (T = 2.00 ns) - PLL /4 output (u_pll/sys_clk_o)
#                               (adjust SYS_CLK_PERIOD to 4.0 for /8=250 MHz if required)
#                  * spi_sclk :    25 MHz (T = 40.0 ns) - External SPI Mode 0 clock
#                  * mem_clk  :   200 MHz (T =  5.0 ns) - External MEMORY DATA clock
#              - Asynchronous clock groups, I/O delays, CDC synchronizer protection,
#                and optimization constraints (max_fanout, path groups, delay priority).
# ==============================================================================

# ------------------------------------------------------------------------------
# 1. Target Clock Periods (ns) - Easily adjustable per instructor target
# ------------------------------------------------------------------------------
set CLK_PERIOD      0.50   ;# 2.000 GHz (always-on reference / SPI reg bank)
set SYS_CLK_PERIOD  2.00   ;#   500 MHz (PLL /4; use 4.00 for /8 = 250 MHz)
set SPI_CLK_PERIOD 40.00   ;#    25 MHz (SPI max frequency, REQ-SPI-01)
set MEM_CLK_PERIOD  5.00   ;#   200 MHz (External MEMORY DATA max frequency)

# ------------------------------------------------------------------------------
# 2. Clock Definitions
# ------------------------------------------------------------------------------
# Always-on reference clock (top-level port)
create_clock -name clk      -period $CLK_PERIOD     [get_ports clk]

# PLL-generated system clock (output pin of black-box macro u_pll)
create_clock -name sys_clk  -period $SYS_CLK_PERIOD [get_pins u_pll/sys_clk_o]

# External SPI serial clock (Mode 0, <= 25 MHz)
create_clock -name spi_sclk -period $SPI_CLK_PERIOD [get_ports spi_sclk]

# External MEMORY DATA clock (<= 200 MHz)
create_clock -name mem_clk  -period $MEM_CLK_PERIOD [get_ports mem_clk]

# Realistic clock uncertainty (jitter/skew budget) and transition
set_clock_uncertainty -setup 0.05 [get_clocks {sys_clk spi_sclk mem_clk}]
set_clock_uncertainty -setup 0.02 [get_clocks clk]
set_clock_uncertainty -hold  0.02 [all_clocks]
set_clock_transition         0.05 [all_clocks]

# ------------------------------------------------------------------------------
# 3. Asynchronous Clock Groups (CDC Boundaries)
#    - spi_sclk x clk : Toggle synchronizer + static 40-bit frame / 2-tx read
#    - clk x sys_clk  : Toggle synchronizer (START) + 2-FF sync (STATUS)
#    - mem_clk x sys_clk : Mutually exclusive ownership via MEM_SEL_AES
# ------------------------------------------------------------------------------
set_clock_groups -asynchronous \
    -group [get_clocks clk] \
    -group [get_clocks sys_clk] \
    -group [get_clocks spi_sclk] \
    -group [get_clocks mem_clk]

# ------------------------------------------------------------------------------
# 4. Reset & Asynchronous Control Paths
# ------------------------------------------------------------------------------
set_false_path -from [get_ports rst_n]

# Protect CDC & AADS Reset Synchronizer flip-flops from synthesis restructuring
if {[sizeof_collection [get_cells -quiet -hier {*sync_ff* *sys_rst_sync_q*}]] > 0} {
    set_dont_touch [get_cells -quiet -hier {*sync_ff* *sys_rst_sync_q*}] true
}

# Multicycle path for 64-bit CTR incrementer (ctr_q + 1):
# - Updates at most once per block (ST_PROCESS_DP), stable >= 10 cycles before u_dp reads it
#   and >= 20 cycles before the next increment. FSM enable paths remain single-cycle.
set ctr_regs [get_cells -quiet u_aes/ctr_q_reg*]
set dp_regs  [get_cells -quiet u_aes/u_dp/*_reg*]
if {[sizeof_collection $ctr_regs] > 0} {
    set_multicycle_path -setup 2 -from $ctr_regs -to $ctr_regs
    set_multicycle_path -hold  1 -from $ctr_regs -to $ctr_regs
    if {[sizeof_collection $dp_regs] > 0} {
        set_multicycle_path -setup 2 -from $ctr_regs -to $dp_regs
        set_multicycle_path -hold  1 -from $ctr_regs -to $dp_regs
    }
}

# ------------------------------------------------------------------------------
# 5. External Input / Output Delay Constraints
# ------------------------------------------------------------------------------
# SPI Interface (referenced to spi_sclk = 40 ns; Mode 0: MOSI setup to posedge, MISO on negedge)
set_input_delay  -clock [get_clocks spi_sclk] -max 2.0 [get_ports {spi_cs_n spi_mosi}]
set_input_delay  -clock [get_clocks spi_sclk] -min 0.2 [get_ports {spi_cs_n spi_mosi}]
set_output_delay -clock [get_clocks spi_sclk] -max 2.0 [get_ports {spi_miso}]
set_output_delay -clock [get_clocks spi_sclk] -min 0.2 [get_ports {spi_miso}]

# MEMORY DATA Interface (referenced to mem_clk = 5 ns; routed to u_mem black-box)
set_input_delay  -clock [get_clocks mem_clk] -max 0.5 [get_ports {mem_i_data mem_i_wr_en mem_i_addr}]
set_input_delay  -clock [get_clocks mem_clk] -min 0.1 [get_ports {mem_i_data mem_i_wr_en mem_i_addr}]
set_output_delay -clock [get_clocks mem_clk] -max 0.5 [get_ports {mem_o_data}]
set_output_delay -clock [get_clocks mem_clk] -min 0.1 [get_ports {mem_o_data}]

# ------------------------------------------------------------------------------
# 6. Synthesis Optimization Constraints (Timing Closure & Fanout Control)
# ------------------------------------------------------------------------------
# Limit fanout to prevent high-capacitance inverter bottlenecks under WLM
set_max_fanout     16   [current_design]
set_max_transition 0.25 [current_design]

# Prioritize critical timing paths in both high-speed domains
group_path -name clk     -weight 5 -critical_range 0.20
group_path -name sys_clk -weight 5 -critical_range 0.50

set_cost_priority -delay
