wvCreateWindow
verdiSetActWin -win $_nWave2
wvGetSignalOpen -win $_nWave2
wvGetSignalSetScope -win $_nWave2 "/minisoc_top_tb"
wvAddSignal -win $_nWave2 -clear
wvAddSignal -win $_nWave2 -group {"1_MEMORIA_ENTRADA_E_SAIDA" \
{/minisoc_top_tb/mem_clk} -height 16 \
{/minisoc_top_tb/u_dut/mem_sel_aes} -height 16 \
{/minisoc_top_tb/mem_i_wr_en} -height 16 \
{/minisoc_top_tb/mem_i_addr\[9:0\]} -height 16 \
{/minisoc_top_tb/mem_i_data\[31:0\]} -height 16 \
{/minisoc_top_tb/mem_o_data\[31:0\]} -height 16 \
}
wvAddSignal -win $_nWave2 -group {"2_CONFIGURACAO_SPI" \
{/minisoc_top_tb/spi_cs_n} -height 16 \
{/minisoc_top_tb/spi_sclk} -height 16 \
{/minisoc_top_tb/spi_mosi} -height 16 \
{/minisoc_top_tb/spi_miso} -height 16 \
{/minisoc_top_tb/u_dut/cfg_mode\[2:0\]} -height 16 \
{/minisoc_top_tb/u_dut/cfg_decrypt} -height 16 \
{/minisoc_top_tb/u_dut/cfg_num_blocks\[31:0\]} -height 16 \
{/minisoc_top_tb/u_dut/cfg_key\[127:0\]} -height 16 \
}
wvAddSignal -win $_nWave2 -group {"3_PLL_E_RESET_AADS" \
{/minisoc_top_tb/clk} -height 16 \
{/minisoc_top_tb/rst_n} -height 16 \
{/minisoc_top_tb/u_dut/pll_enable} -height 16 \
{/minisoc_top_tb/u_dut/pll_div_sel\[1:0\]} -height 16 \
{/minisoc_top_tb/u_dut/pll_locked} -height 16 \
{/minisoc_top_tb/u_dut/sys_clk} -height 16 \
{/minisoc_top_tb/u_dut/sys_rst_n} -height 16 \
}
wvAddSignal -win $_nWave2 -group {"4_START_CDC_E_DONE" \
{/minisoc_top_tb/u_dut/aes_start_clk} -height 16 \
{/minisoc_top_tb/u_dut/start_toggle_clk_q} -height 16 \
{/minisoc_top_tb/u_dut/aes_start_sys} -height 16 \
{/minisoc_top_tb/u_dut/aes_busy_sys} -height 16 \
{/minisoc_top_tb/u_dut/aes_done_sys} -height 16 \
{/minisoc_top_tb/u_dut/aes_done_clk} -height 16 \
{/minisoc_top_tb/u_dut/aes_error_sys} -height 16 \
{/minisoc_top_tb/u_dut/aes_blocks_done_sys\[8:0\]} -height 16 \
}
wvAddSignal -win $_nWave2 -group {"5_VERIF_PASS_ERR" \
{/minisoc_top_tb/pass_cnt\[31:0\]} -height 16 \
{/minisoc_top_tb/err_cnt\[31:0\]} -height 16 \
}
wvGetSignalClose -win $_nWave2
wvZoomAll -win $_nWave2
