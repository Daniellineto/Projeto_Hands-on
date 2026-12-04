// ==============================================================================
// Testbench: minisoc_top_tb
// Description: End-to-End Integration Testbench for MiniSoC AES v1.0
//              (Block Guide Sec. 9 - 14-Step Programming Model)
//              - Instantiates ONLY minisoc_top with its exact top-level ports:
//                CLK (clk = 2 GHz), RESET (rst_n), SPI (spi_sclk = 25 MHz,
//                spi_cs_n, spi_mosi, spi_miso), and MEMORY DATA (mem_clk = 200 MHz,
//                mem_i_data, mem_i_wr_en, mem_i_addr, mem_o_data).
//              - Executes full 14-step flows (Encrypt + Decrypt in-place):
//                  * TEST 1: Reset & VERSION check via SPI
//                  * TEST 2: ECB Mode (4 blocks, PLL /4 = 500 MHz)
//                  * TEST 3: CBC Mode (4 blocks, PLL /8 = 250 MHz)
//                  * TEST 4: CTR Mode (4 blocks, PLL /2 = 1000 MHz)
//                  * TEST 5: Invalid config via SPI (ERROR=1) & recovery
// ==============================================================================

module minisoc_top_tb;

    `include "minisoc_aes_ref_vectors.svh"

    // --------------------------------------------------------------------------
    // SPI Register Map & Constants (Block Guide Sec. 6 & 8)
    // --------------------------------------------------------------------------
    localparam logic [5:0] ADDR_KEY0           = 6'h00;
    localparam logic [5:0] ADDR_KEY1           = 6'h01;
    localparam logic [5:0] ADDR_KEY2           = 6'h02;
    localparam logic [5:0] ADDR_KEY3           = 6'h03;
    localparam logic [5:0] ADDR_IV0            = 6'h04;
    localparam logic [5:0] ADDR_IV1            = 6'h05;
    localparam logic [5:0] ADDR_IV2            = 6'h06;
    localparam logic [5:0] ADDR_IV3            = 6'h07;
    localparam logic [5:0] ADDR_COUNTER_HI     = 6'h08;
    localparam logic [5:0] ADDR_COUNTER_LO     = 6'h09;
    localparam logic [5:0] ADDR_NUM_BLOCKS     = 6'h0A;
    localparam logic [5:0] ADDR_AES_CONTROL    = 6'h0B;
    localparam logic [5:0] ADDR_AES_STATUS     = 6'h0C;
    localparam logic [5:0] ADDR_VERSION        = 6'h0D;
    localparam logic [5:0] ADDR_SYSTEM_CONTROL = 6'h0E;
    localparam logic [5:0] ADDR_SYSTEM_STATUS  = 6'h0F;
    localparam logic [5:0] ADDR_NOP            = 6'h3F;

    localparam logic [2:0] MODE_ECB  = 3'b000;
    localparam logic [2:0] MODE_CBC  = 3'b001;
    localparam logic [2:0] MODE_CTR  = 3'b101;
    localparam logic [2:0] MODE_RSV6 = 3'b110;

    // 25 MHz SPI SCLK -> half-period = 20.0 ns
    localparam realtime SPI_HALF_PERIOD = 20.0;

    // --------------------------------------------------------------------------
    // Top-Level Interface Signals (Exact Block Guide Sec. 3 Names)
    // --------------------------------------------------------------------------
    logic        clk;
    logic        rst_n;

    logic        spi_sclk;
    logic        spi_cs_n;
    logic        spi_mosi;
    logic        spi_miso;

    logic        mem_clk;
    logic [31:0] mem_i_data;
    logic        mem_i_wr_en;
    logic [9:0]  mem_i_addr;
    logic [31:0] mem_o_data;

    // Reference Clock: 2.000 GHz (T = 0.5 ns)
    initial begin
        clk = 1'b0;
        forever #0.25 clk = ~clk;
    end

    // External MEMORY DATA Clock: 200 MHz (T = 5.0 ns)
    initial begin
        mem_clk = 1'b0;
        forever #2.5 mem_clk = ~mem_clk;
    end

    // --------------------------------------------------------------------------
    // DUT Instantiation (minisoc_top)
    // --------------------------------------------------------------------------
    minisoc_top u_dut (
        .clk         (clk),
        .rst_n       (rst_n),
        .spi_sclk    (spi_sclk),
        .spi_cs_n    (spi_cs_n),
        .spi_mosi    (spi_mosi),
        .spi_miso    (spi_miso),
        .mem_clk     (mem_clk),
        .mem_i_data  (mem_i_data),
        .mem_i_wr_en (mem_i_wr_en),
        .mem_i_addr  (mem_i_addr),
        .mem_o_data  (mem_o_data)
    );

    // --------------------------------------------------------------------------
    // Verification Counters & Lint-Clean Timing Helpers
    // --------------------------------------------------------------------------
    int   err_cnt;
    int   pass_cnt;
    logic tb_tick;

    task automatic wait_clk_cycles(input int n);
        repeat (n) @(posedge clk) tb_tick = ~tb_tick;
    endtask

    task automatic wait_mem_cycles(input int n);
        repeat (n) @(posedge mem_clk) tb_tick = ~tb_tick;
    endtask

    // --------------------------------------------------------------------------
    // SPI Master BFM (Mode 0, MSB-first, 40-bit frame, 25 MHz)
    // --------------------------------------------------------------------------
    task automatic spi_transfer_40b(
        input  logic [39:0] tx_frame,
        output logic [39:0] rx_frame
    );
        rx_frame = 40'd0;
        spi_sclk = 1'b0;
        spi_mosi = tx_frame[39];
        spi_cs_n = 1'b0;

        for (int i = 39; i >= 0; i--) begin
            spi_mosi = tx_frame[i];
            #(SPI_HALF_PERIOD) spi_sclk = 1'b1; // Rising: sample MOSI & MISO
            rx_frame[i] = spi_miso;
            #(SPI_HALF_PERIOD) spi_sclk = 1'b0; // Falling: slave updates MISO
        end

        #(SPI_HALF_PERIOD) spi_cs_n = 1'b1;
        #(SPI_HALF_PERIOD) spi_mosi = 1'b0;
    endtask

    task automatic spi_write(
        input logic [5:0]  addr,
        input logic [31:0] wdata
    );
        logic [39:0] unused_rx;
        spi_transfer_40b({1'b0, addr, 1'b0, wdata}, unused_rx);
    endtask

    task automatic spi_read(
        input  logic [5:0]  addr,
        output logic [31:0] rdata
    );
        logic [39:0] rx1;
        logic [39:0] rx2;
        spi_transfer_40b({1'b1, addr, 1'b0, 32'h0000_0000}, rx1);
        spi_transfer_40b({1'b0, ADDR_NOP, 1'b0, 32'h0000_0000}, rx2);
        rdata = rx2[31:0];
    endtask

    // --------------------------------------------------------------------------
    // External MEMORY DATA BFM (200 MHz)
    // --------------------------------------------------------------------------
    task automatic ext_write_word(
        input logic [9:0]  addr,
        input logic [31:0] data
    );
        @(posedge mem_clk) begin
            mem_i_wr_en <= 1'b1;
            mem_i_addr  <= addr;
            mem_i_data  <= data;
        end
        @(posedge mem_clk) mem_i_wr_en <= 1'b0;
    endtask

    task automatic ext_read_word(
        input  logic [9:0]  addr,
        output logic [31:0] data
    );
        @(posedge mem_clk) begin
            mem_i_wr_en <= 1'b0;
            mem_i_addr  <= addr;
        end
        wait_mem_cycles(1);
        @(posedge mem_clk) data = mem_o_data;
    endtask

    task automatic ext_write_block(
        input int           blk_idx,
        input logic [127:0] blk_data
    );
        logic [9:0] base_addr;
        base_addr = 10'(blk_idx * 4);
        ext_write_word(base_addr + 10'd0, blk_data[127:96]);
        ext_write_word(base_addr + 10'd1, blk_data[95:64]);
        ext_write_word(base_addr + 10'd2, blk_data[63:32]);
        ext_write_word(base_addr + 10'd3, blk_data[31:0]);
    endtask

    task automatic ext_read_block(
        input  int           blk_idx,
        output logic [127:0] blk_data
    );
        logic [9:0]  base_addr;
        logic [31:0] w0, w1, w2, w3;
        base_addr = 10'(blk_idx * 4);
        ext_read_word(base_addr + 10'd0, w0);
        ext_read_word(base_addr + 10'd1, w1);
        ext_read_word(base_addr + 10'd2, w2);
        ext_read_word(base_addr + 10'd3, w3);
        blk_data = {w0, w1, w2, w3};
    endtask

    // --------------------------------------------------------------------------
    // Full 14-Step Programming Model Task (Block Guide Sec. 9)
    // --------------------------------------------------------------------------
    task automatic run_14step_flow(
        input string       label,
        input logic [2:0]  mode,
        input logic        decrypt,
        input logic [1:0]  pll_div,
        input int          n_blocks,
        input logic        load_plaintext
    );
        logic [31:0]  status;
        logic [127:0] got_blk;
        logic [127:0] exp_blk;
        int           poll_cnt;
        int           mismatches;

        // Step 1: Select MEM_SEL_AES = 0 (keep PLL state unchanged)
        spi_write(ADDR_SYSTEM_CONTROL, {28'd0, pll_div, 1'b0, 1'b0});

        // Step 2: Load input blocks via MEMORY DATA (when requested)
        if (load_plaintext) begin
            wait_mem_cycles(1);
            for (int i = 0; i < n_blocks; i++) begin
                ext_write_block(i, REF_PT_BLOCKS[i]);
            end
        end

        // Step 3: Program KEY0..KEY3
        spi_write(ADDR_KEY0, REF_KEY[127:96]);
        spi_write(ADDR_KEY1, REF_KEY[95:64]);
        spi_write(ADDR_KEY2, REF_KEY[63:32]);
        spi_write(ADDR_KEY3, REF_KEY[31:0]);

        // Step 4: Program IV0..IV3
        spi_write(ADDR_IV0, REF_IV[127:96]);
        spi_write(ADDR_IV1, REF_IV[95:64]);
        spi_write(ADDR_IV2, REF_IV[63:32]);
        spi_write(ADDR_IV3, REF_IV[31:0]);

        // Step 5: Program COUNTER_HI / COUNTER_LO
        spi_write(ADDR_COUNTER_HI, REF_CTR[63:32]);
        spi_write(ADDR_COUNTER_LO, REF_CTR[31:0]);

        // Step 6: Program NUM_BLOCKS (1..256)
        spi_write(ADDR_NUM_BLOCKS, 32'(n_blocks));

        // Step 7: Program MODE and DECRYPT in AES_CONTROL (START = 0)
        spi_write(ADDR_AES_CONTROL, {27'd0, mode, decrypt, 1'b0});

        // Step 8: Program PLL_DIV_SEL and set PLL_ENABLE = 1
        spi_write(ADDR_SYSTEM_CONTROL, {28'd0, pll_div, 1'b1, 1'b0});

        // Step 9: Poll SYSTEM_STATUS until PLL_LOCKED == 1
        poll_cnt = 0;
        status   = 32'd0;
        while ((status[0] !== 1'b1) && (poll_cnt < 20)) begin
            spi_read(ADDR_SYSTEM_STATUS, status);
            poll_cnt++;
        end
        if (status[0] !== 1'b1) begin
            $display("  [FAIL] %s Step 9: PLL did not lock!", label);
            err_cnt++;
            return;
        end

        // Step 10: Transfer memory ownership to AES (MEM_SEL_AES = 1)
        spi_write(ADDR_SYSTEM_CONTROL, {28'd0, pll_div, 1'b1, 1'b1});

        // Step 11: Write START = 1 in AES_CONTROL
        spi_write(ADDR_AES_CONTROL, {27'd0, mode, decrypt, 1'b1});

        // Step 12: Poll AES_STATUS until DONE == 1; ERROR must remain 0
        poll_cnt = 0;
        status   = 32'd0;
        while ((status[1] !== 1'b1) && (poll_cnt < 50)) begin
            spi_read(ADDR_AES_STATUS, status);
            poll_cnt++;
        end

        if ((status[1] !== 1'b1) || (status[2] !== 1'b0) || (status[11:3] !== 9'(n_blocks))) begin
            $display("  [FAIL] %s Step 12: AES_STATUS=32'h%08h (DONE=%0b ERR=%0b BLKS=%0d)",
                     label, status, status[1], status[2], status[11:3]);
            err_cnt++;
        end else begin
            pass_cnt++;
        end

        // Step 13: Return memory ownership to user (MEM_SEL_AES = 0)
        spi_write(ADDR_SYSTEM_CONTROL, {28'd0, pll_div, 1'b1, 1'b0});

        // Step 14: Read resulting blocks via MEMORY DATA and verify against reference
        wait_mem_cycles(1);
        mismatches = 0;
        for (int i = 0; i < n_blocks; i++) begin
            ext_read_block(i, got_blk);
            if (decrypt) begin
                exp_blk = REF_PT_BLOCKS[i];
            end else begin
                case (mode)
                    MODE_ECB: exp_blk = REF_ECB_CT_BLOCKS[i];
                    MODE_CBC: exp_blk = REF_CBC_CT_BLOCKS[i];
                    MODE_CTR: exp_blk = REF_CTR_CT_BLOCKS[i];
                    default:  exp_blk = 128'd0;
                endcase
            end

            if (got_blk !== exp_blk) begin
                $display("  [FAIL] %s Step 14 blk[%0d]: got %032h, exp %032h",
                         label, i, got_blk, exp_blk);
                mismatches++;
                err_cnt++;
            end
        end

        if (mismatches == 0) begin
            $display("  [PASS] %-28s | %0d/%0d blocks verified | AES_STATUS=32'h%08h",
                     label, n_blocks, n_blocks, status);
            pass_cnt++;
        end
    endtask

    // --------------------------------------------------------------------------
    // Main End-to-End Test Sequence
    // --------------------------------------------------------------------------
    logic [31:0] rdata;

    initial begin
        err_cnt     = 0;
        pass_cnt    = 0;
        tb_tick     = 1'b0;
        rst_n       = 1'b0;
        spi_sclk    = 1'b0;
        spi_cs_n    = 1'b1;
        spi_mosi    = 1'b0;
        mem_i_wr_en = 1'b0;
        mem_i_addr  = 10'd0;
        mem_i_data  = 32'd0;

        wait_clk_cycles(20);
        rst_n = 1'b1;
        wait_clk_cycles(20);

        $display("========================================================================");
        $display("   MiniSoC AES v1.0 - End-to-End Top-Level Testbench (14-Step Flow)     ");
        $display("========================================================================");

        // TEST 1: Initial Reset & VERSION Check
        $display("\n[TEST 1] Initial Reset & SPI Front-End Alive:");
        spi_read(ADDR_VERSION, rdata);
        if (rdata !== 32'h0001_0000) begin
            $display("  [FAIL] VERSION: got 32'h%08h, exp 32'h00010000", rdata);
            err_cnt++;
        end else begin
            $display("  [PASS] VERSION = 32'h%08h (bootstrap on always-on clk)", rdata);
            pass_cnt++;
        end

        // TEST 2: Full 14-Step ECB (4 blocks, PLL /4 = 500 MHz)
        $display("\n[TEST 2] End-to-End 14-Step ECB Mode (4 blocks, PLL /4 = 500 MHz):");
        run_14step_flow("ECB Encrypt (/4, 4 blks)", MODE_ECB, 1'b0, 2'b10, 4, 1'b1);
        run_14step_flow("ECB Decrypt (/4, 4 blks)", MODE_ECB, 1'b1, 2'b10, 4, 1'b0);

        // TEST 3: Full 14-Step CBC (4 blocks, PLL /8 = 250 MHz)
        $display("\n[TEST 3] End-to-End 14-Step CBC Mode (4 blocks, PLL /8 = 250 MHz):");
        run_14step_flow("CBC Encrypt (/8, 4 blks)", MODE_CBC, 1'b0, 2'b11, 4, 1'b1);
        run_14step_flow("CBC Decrypt (/8, 4 blks)", MODE_CBC, 1'b1, 2'b11, 4, 1'b0);

        // TEST 4: Full 14-Step CTR (4 blocks, PLL /2 = 1000 MHz)
        $display("\n[TEST 4] End-to-End 14-Step CTR Mode (4 blocks, PLL /2 = 1000 MHz):");
        run_14step_flow("CTR Encrypt (/2, 4 blks)", MODE_CTR, 1'b0, 2'b01, 4, 1'b1);
        run_14step_flow("CTR Decrypt (/2, 4 blks)", MODE_CTR, 1'b1, 2'b01, 4, 1'b0);

        // TEST 5: End-to-End Invalid Config via SPI (NUM_BLOCKS=0) -> ERROR=1
        $display("\n[TEST 5] End-to-End Invalid Config via SPI (ERROR=1) & Recovery:");
        spi_write(ADDR_NUM_BLOCKS, 32'd0);
        spi_write(ADDR_SYSTEM_CONTROL, {28'd0, 2'b10, 1'b1, 1'b1});
        spi_write(ADDR_AES_CONTROL, {27'd0, MODE_RSV6, 1'b0, 1'b1});
        wait_clk_cycles(40);
        spi_read(ADDR_AES_STATUS, rdata);
        if ((rdata[2] !== 1'b1) || (rdata[1] !== 1'b0) || (rdata[0] !== 1'b0)) begin
            $display("  [FAIL] Invalid config via SPI: expected ERROR=1, got AES_STATUS=32'h%08h", rdata);
            err_cnt++;
        end else begin
            $display("  [PASS] Invalid config via SPI flagged ERROR=1 (AES_STATUS=32'h%08h)", rdata);
            pass_cnt++;
        end

        // Recovery with valid 1-block ECB at /1 (2 GHz)
        run_14step_flow("Recovery ECB (/1, 1 blk)", MODE_ECB, 1'b0, 2'b00, 1, 1'b1);

        // Final Summary
        $display("\n========================================================================");
        if (err_cnt == 0) begin
            $display("   OVERALL RESULT: PASS (0 errors, %0d checks passed)", pass_cnt);
            $display("   - Full 14-step programming model verified on minisoc_top v1.0");
            $display("   - ECB (/4), CBC (/8), CTR (/2) & Recovery (/1) all PASS");
        end else begin
            $display("   OVERALL RESULT: FAIL (%0d errors, %0d checks passed)", err_cnt, pass_cnt);
        end
        $display("========================================================================");

        wait_clk_cycles(20);
        $finish;
    end

    initial begin
        $fsdbDumpfile("waves.fsdb");
        $fsdbDumpvars(0, minisoc_top_tb);
    end

endmodule
