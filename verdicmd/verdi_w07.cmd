wvCreateWindow
verdiSetActWin -win $_nWave2
wvGetSignalOpen -win $_nWave2
wvGetSignalSetScope -win $_nWave2 "/minisoc_top_tb"
wvAddSignal -win $_nWave2 -clear
wvAddSignal -win $_nWave2 -group {"G1_TOP_CLK_RST_PLL" \
{/minisoc_top_tb/clk} -height 16 \
{/minisoc_top_tb/rst_n} -height 16 \
{/minisoc_top_tb/u_dut/pll_enable} -height 16 \
{/minisoc_top_tb/u_dut/pll_div_sel\[1:0\]} -height 16 \
{/minisoc_top_tb/u_dut/pll_locked} -height 16 \
{/minisoc_top_tb/u_dut/sys_clk} -height 16 \
{/minisoc_top_tb/u_dut/sys_rst_n} -height 16 \
}
wvAddSignal -win $_nWave2 -group {"G2_TOP_SPI" \
{/minisoc_top_tb/spi_cs_n} -height 16 \
{/minisoc_top_tb/spi_sclk} -height 16 \
{/minisoc_top_tb/spi_mosi} -height 16 \
{/minisoc_top_tb/spi_miso} -height 16 \
{/minisoc_top_tb/u_dut/mem_sel_aes} -height 16 \
}
wvAddSignal -win $_nWave2 -group {"G3_CDC_START_STATUS" \
{/minisoc_top_tb/u_dut/aes_start_clk} -height 16 \
{/minisoc_top_tb/u_dut/start_toggle_clk_q} -height 16 \
{/minisoc_top_tb/u_dut/aes_start_sys} -height 16 \
{/minisoc_top_tb/u_dut/aes_busy_sys} -height 16 \
{/minisoc_top_tb/u_dut/aes_done_sys} -height 16 \
{/minisoc_top_tb/u_dut/aes_error_sys} -height 16 \
{/minisoc_top_tb/u_dut/aes_blocks_done_sys\[8:0\]} -height 16 \
}
wvAddSignal -win $_nWave2 -group {"G4_TOP_MEM_DATA" \
{/minisoc_top_tb/mem_clk} -height 16 \
{/minisoc_top_tb/mem_i_wr_en} -height 16 \
{/minisoc_top_tb/mem_i_addr\[9:0\]} -height 16 \
{/minisoc_top_tb/mem_i_data\[31:0\]} -height 16 \
{/minisoc_top_tb/mem_o_data\[31:0\]} -height 16 \
}
wvAddSignal -win $_nWave2 -group {"G5_VERIF" \
{/minisoc_top_tb/pass_cnt\[31:0\]} -height 16 \
{/minisoc_top_tb/err_cnt\[31:0\]} -height 16 \
}
wvGetSignalClose -win $_nWave2
wvZoomAll -win $_nWave2
