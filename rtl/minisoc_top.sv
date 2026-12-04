// ==============================================================================
// Module: minisoc_top
// Description: MiniSoC AES Top-Level Integration (Block Guide Sec. 3, 4.2, 10)
//              - Exposes exact top-level interfaces: CLK, RESET, SPI, MEMORY DATA.
//              - Integrates:
//                  1. minisoc_spi      (always-on clk domain + spi_sclk CDC)
//                  2. minisoc_pll_mock (clk 2 GHz -> gated sys_clk & locked)
//                  3. minisoc_aes_top  (sys_clk domain, AADS sys_rst_n)
//                  4. minisoc_memory   (1024x32 shared SRAM, MEM_SEL_AES mux)
//              - Implements:
//                  * AADS 4-stage Reset Synchronizer for sys_clk domain
//                    (asserted asynchronously on !rst_n || !pll_locked,
//                     deasserted synchronously after 4 rising edges of sys_clk)
//                  * CDC Toggle Synchronizer for aes_start (clk -> sys_clk)
//                  * CDC 2-FF Synchronizer for AES status (sys_clk -> clk)
// ==============================================================================

module minisoc_top (
    // CLK Group (Always-On 2 GHz Reference)
    input  logic        clk,

    // RESET Group (Global Active-Low Reset)
    input  logic        rst_n,

    // SPI Group (Mode 0, <= 25 MHz)
    input  logic        spi_sclk,
    input  logic        spi_cs_n,
    input  logic        spi_mosi,
    output logic        spi_miso,

    // MEMORY DATA Group (External Shared SRAM Port, <= 200 MHz, no reset)
    input  logic        mem_clk,
    input  logic [31:0] mem_i_data,
    input  logic        mem_i_wr_en,
    input  logic [9:0]  mem_i_addr,
    output logic [31:0] mem_o_data
);

    // --------------------------------------------------------------------------
    // Internal Interconnect Wires
    // --------------------------------------------------------------------------
    // PLL <-> SPI & AES Clock/Reset
    logic         pll_enable;
    logic [1:0]   pll_div_sel;
    logic         pll_locked;
    logic         sys_clk;
    logic         sys_rst_n;

    // SPI Configuration (clk domain, quasi-static during AES operation)
    logic [127:0] cfg_key;
    logic [127:0] cfg_iv;
    logic [63:0]  cfg_counter;
    logic [31:0]  cfg_num_blocks;
    logic [2:0]   cfg_mode;
    logic         cfg_decrypt;
    logic         aes_start_clk;
    logic         mem_sel_aes;

    // AES Status (sys_clk domain -> synchronized to clk domain)
    logic         aes_busy_sys;
    logic         aes_done_sys;
    logic         aes_error_sys;
    logic [8:0]   aes_blocks_done_sys;

    logic         aes_busy_clk;
    logic         aes_done_clk;
    logic         aes_error_clk;
    logic [8:0]   aes_blocks_done_clk;

    // AES <-> Shared Memory
    logic         aes_mem_wr_en;
    logic [9:0]   aes_mem_addr;
    logic [31:0]  aes_mem_wdata;
    logic [31:0]  aes_mem_rdata;

    // --------------------------------------------------------------------------
    // 1. PLL Mock Model (2 GHz clk -> divided & gated sys_clk)
    // --------------------------------------------------------------------------
    minisoc_pll_mock u_pll (
        .clk_i         (clk),
        .rst_ni        (rst_n),
        .pll_en_i      (pll_enable),
        .pll_div_sel_i (pll_div_sel),
        .sys_clk_o     (sys_clk),
        .locked_o      (pll_locked)
    );

    // --------------------------------------------------------------------------
    // 2. System Domain Reset Synchronizer (Sec. 4.2: AADS 4-stage)
    //    - Asserts asynchronously whenever rst_n=0 or pll_locked=0.
    //    - Deasserts synchronously after 4 rising edges of sys_clk once
    //      PLL has locked and released sys_clk for deterministic initialization.
    // --------------------------------------------------------------------------
    logic       sys_rst_async_n;
    logic [3:0] sys_rst_sync_q;

    assign sys_rst_async_n = rst_n & pll_locked;

    always_ff @(posedge sys_clk or negedge sys_rst_async_n) begin
        if (!sys_rst_async_n) begin
            sys_rst_sync_q <= 4'b0000;
        end else begin
            sys_rst_sync_q <= {sys_rst_sync_q[2:0], 1'b1};
        end
    end

    assign sys_rst_n = sys_rst_sync_q[3];

    // --------------------------------------------------------------------------
    // 3. CDC: aes_start Pulse (clk 2 GHz -> sys_clk) via Toggle Synchronizer
    //    - A 1-cycle pulse in clk (0.5 ns) would be missed by divided sys_clk
    //      (/2, /4, /8). Toggle synchronization guarantees reliable capture.
    // --------------------------------------------------------------------------
    logic start_toggle_clk_q;
    logic start_sync_ff1_q;
    logic start_sync_ff2_q;
    logic start_sync_ff3_q;
    logic aes_start_sys;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            start_toggle_clk_q <= 1'b0;
        end else if (aes_start_clk) begin
            start_toggle_clk_q <= ~start_toggle_clk_q;
        end
    end

    always_ff @(posedge sys_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            start_sync_ff1_q <= 1'b0;
            start_sync_ff2_q <= 1'b0;
            start_sync_ff3_q <= 1'b0;
        end else begin
            start_sync_ff1_q <= start_toggle_clk_q;
            start_sync_ff2_q <= start_sync_ff1_q;
            start_sync_ff3_q <= start_sync_ff2_q;
        end
    end

    assign aes_start_sys = start_sync_ff2_q ^ start_sync_ff3_q;

    // --------------------------------------------------------------------------
    // 4. CDC: AES Status Signals (sys_clk -> clk) via 2-FF Synchronizer
    // --------------------------------------------------------------------------
    logic       busy_sync_ff1_q,  busy_sync_ff2_q;
    logic       done_sync_ff1_q,  done_sync_ff2_q;
    logic       err_sync_ff1_q,   err_sync_ff2_q;
    logic [8:0] blks_sync_ff1_q,  blks_sync_ff2_q;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            busy_sync_ff1_q <= 1'b0;
            busy_sync_ff2_q <= 1'b0;
            done_sync_ff1_q <= 1'b0;
            done_sync_ff2_q <= 1'b0;
            err_sync_ff1_q  <= 1'b0;
            err_sync_ff2_q  <= 1'b0;
            blks_sync_ff1_q <= 9'd0;
            blks_sync_ff2_q <= 9'd0;
        end else begin
            busy_sync_ff1_q <= aes_busy_sys;
            busy_sync_ff2_q <= busy_sync_ff1_q;
            done_sync_ff1_q <= aes_done_sys;
            done_sync_ff2_q <= done_sync_ff1_q;
            err_sync_ff1_q  <= aes_error_sys;
            err_sync_ff2_q  <= err_sync_ff1_q;
            blks_sync_ff1_q <= aes_blocks_done_sys;
            blks_sync_ff2_q <= blks_sync_ff1_q;
        end
    end

    assign aes_busy_clk        = busy_sync_ff2_q;
    assign aes_done_clk        = done_sync_ff2_q;
    assign aes_error_clk       = err_sync_ff2_q;
    assign aes_blocks_done_clk = blks_sync_ff2_q;

    // --------------------------------------------------------------------------
    // 5. SPI Front-End & Register Bank (Always-On clk Domain)
    // --------------------------------------------------------------------------
    minisoc_spi u_spi (
        .clk_i             (clk),
        .rst_ni            (rst_n),
        .spi_sclk_i        (spi_sclk),
        .spi_cs_ni         (spi_cs_n),
        .spi_mosi_i        (spi_mosi),
        .spi_miso_o        (spi_miso),
        .cfg_key_o         (cfg_key),
        .cfg_iv_o          (cfg_iv),
        .cfg_counter_o     (cfg_counter),
        .cfg_num_blocks_o  (cfg_num_blocks),
        .cfg_mode_o        (cfg_mode),
        .cfg_decrypt_o     (cfg_decrypt),
        .aes_start_o       (aes_start_clk),
        .aes_busy_i        (aes_busy_clk),
        .aes_done_i        (aes_done_clk),
        .aes_error_i       (aes_error_clk),
        .aes_blocks_done_i (aes_blocks_done_clk),
        .mem_sel_aes_o     (mem_sel_aes),
        .pll_enable_o      (pll_enable),
        .pll_div_sel_o     (pll_div_sel),
        .pll_locked_i      (pll_locked)
    );

    // --------------------------------------------------------------------------
    // 6. AES-128 Multi-Block Engine (sys_clk / sys_rst_n Domain)
    // --------------------------------------------------------------------------
    minisoc_aes_top u_aes (
        .clk_i            (sys_clk),
        .rst_ni           (sys_rst_n),
        .start_i          (aes_start_sys),
        .cfg_decrypt_i    (cfg_decrypt),
        .cfg_mode_i       (cfg_mode),
        .cfg_num_blocks_i (cfg_num_blocks),
        .cfg_key_i        (cfg_key),
        .cfg_iv_i         (cfg_iv),
        .cfg_counter_i    (cfg_counter),
        .busy_o           (aes_busy_sys),
        .done_o           (aes_done_sys),
        .error_o          (aes_error_sys),
        .blocks_done_o    (aes_blocks_done_sys),
        .mem_wr_en_o      (aes_mem_wr_en),
        .mem_addr_o       (aes_mem_addr),
        .mem_wdata_o      (aes_mem_wdata),
        .mem_rdata_i      (aes_mem_rdata)
    );

    // --------------------------------------------------------------------------
    // 7. Shared Single-Port SRAM (1024 x 32 bits, MEM_SEL_AES Arbitration)
    // --------------------------------------------------------------------------
    minisoc_memory u_mem (
        .mem_sel_aes_i (mem_sel_aes),
        .ext_clk_i     (mem_clk),
        .ext_wr_en_i   (mem_i_wr_en),
        .ext_addr_i    (mem_i_addr),
        .ext_wdata_i   (mem_i_data),
        .ext_rdata_o   (mem_o_data),
        .aes_clk_i     (sys_clk),
        .aes_wr_en_i   (aes_mem_wr_en),
        .aes_addr_i    (aes_mem_addr),
        .aes_wdata_i   (aes_mem_wdata),
        .aes_rdata_o   (aes_mem_rdata)
    );

endmodule
