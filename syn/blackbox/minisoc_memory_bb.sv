// ==============================================================================
// Synthesis Black-Box Stub: minisoc_memory
// Description: Empty black-box wrapper for Synopsys Design Compiler (Week 8).
//              Preserves exact port interface of rtl/minisoc_mem/minisoc_memory.sv
//              so minisoc_top elaborates cleanly while treating the 1024x32
//              shared SRAM as a memory macro black-box (LIM-MEM-01).
// ==============================================================================

(* black_box *)
module minisoc_memory (
    input  logic        mem_sel_aes_i,
    input  logic        ext_clk_i,
    input  logic        ext_wr_en_i,
    input  logic [9:0]  ext_addr_i,
    input  logic [31:0] ext_wdata_i,
    output logic [31:0] ext_rdata_o,
    input  logic        aes_clk_i,
    input  logic        aes_wr_en_i,
    input  logic [9:0]  aes_addr_i,
    input  logic [31:0] aes_wdata_i,
    output logic [31:0] aes_rdata_o
);
endmodule
