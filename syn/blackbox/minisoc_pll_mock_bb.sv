// ==============================================================================
// Synthesis Black-Box Stub: minisoc_pll_mock
// Description: Empty black-box wrapper for Synopsys Design Compiler (Week 8).
//              Preserves exact port interface of rtl/minisoc_pll/minisoc_pll_mock.sv
//              so minisoc_top elaborates cleanly while treating u_pll as an
//              analog/macro black-box (LIM-PLL-01).
// ==============================================================================

(* black_box *)
module minisoc_pll_mock #(
    parameter logic [7:0] LOCK_MIN_CYCLES = 8'd16,
    parameter logic [7:0] LFSR_SEED       = 8'hA5
) (
    input  logic       clk_i,
    input  logic       rst_ni,
    input  logic       pll_en_i,
    input  logic [1:0] pll_div_sel_i,
    output logic       sys_clk_o,
    output logic       locked_o
);
endmodule
