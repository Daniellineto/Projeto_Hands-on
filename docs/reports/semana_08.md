# Relatório Semanal 08 — Síntese Inicial e Baseline (RTL v1.0)

**Data de entrega:** 11/12/2026  
**Autor:** Daniel Lima Neto  
**Ferramenta:** Synopsys Design Compiler `X-2025.06-SP2` (`compile_ultra -timing_high_effort_script`)  
**Biblioteca PDK:** `saed32rvt_tt1p05v25c` (`saed32rvt_tt1v25c.db` — 32 nm RVT, $V_{DD} = 1{,}05\text{ V}$, $T = 25\,^\circ\text{C}$)

---

## 1. Resumo das Atividades Realizadas

1. **Escrita das Restrições de Timing (`syn/minisoc_top.sdc`):**
   - Criação do arquivo SDC dedicado [`syn/minisoc_top.sdc`](../../syn/minisoc_top.sdc) definindo os 4 domínios de clock do MiniSoC AES:
     - **`clk`:** `2,000 GHz` ($T = 0{,}50\text{ ns}$) na porta externa `clk` (referência *always-on* / banco SPI).
     - **`sys_clk`:** `500 MHz` ($T = 2{,}00\text{ ns}$, divisor `/4`) no pino de saída do PLL `u_pll/sys_clk_o`.
     - **`spi_sclk`:** `25 MHz` ($T = 40{,}00\text{ ns}$) na porta externa `spi_sclk` (`REQ-SPI-01`).
     - **`mem_clk`:** `200 MHz` ($T = 5{,}00\text{ ns}$) na porta externa `mem_clk`.
   - Declaração de `set_clock_groups -asynchronous` entre os 4 domínios (`clk`, `sys_clk`, `spi_sclk`, `mem_clk`), `set_clock_uncertainty`, `set_clock_transition`, `set_input_delay` / `set_output_delay` nas interfaces SPI e `MEMORY DATA`, `set_false_path` em `rst_n` e proteção `set_dont_touch` nos flip-flops sincronizadores de CDC e reset AADS (`*sync_ff*`, `*sys_rst_sync_q*`).
   - Restrições de otimização de síntese: `set_max_fanout 16`, `set_max_transition 0.25`, `group_path -weight 5` em `clk` e `sys_clk` e `set_cost_priority -delay`.

2. **Tratamento de `minisoc_pll_mock` e `minisoc_memory` como Caixas-Pretas (Black-Boxes):**
   - Criação dos stubs `(* black_box *)` [`syn/blackbox/minisoc_pll_mock_bb.sv`](../../syn/blackbox/minisoc_pll_mock_bb.sv) e [`syn/blackbox/minisoc_memory_bb.sv`](../../syn/blackbox/minisoc_memory_bb.sv) preservando exatamente as interfaces do RTL, protegidos com `set_dont_touch` em [`syn/synth_file.tcl`](../../syn/synth_file.tcl).
   - Validado em `minisoc_top_check_design.rpt`: **`Black box (LINT-55): 2`** (`u_pll` e `u_mem` preservadas como macros, evitando síntese comportamental do LFSR do PLL e dos 32.768 bits da SRAM em flip-flops).

3. **Síntese Lógica do RTL v1.0 (`minisoc_top` e Submódulos):**
   - Execução completa do fluxo no Design Compiler (`make -f scripts/MakeFile synth_top` e submódulos individuais), gerando netlists (`syn/*_syn.v`), bancos DDC (`syn/*_syn.ddc`), SVF e relatórios de `check_design`, `area`, `timing`, `power`, `constraint` e `qor`.

---

## 2. Relatório de Baseline (Área, Timing, Potência e DRC)

### 2.1 Tabela Consolidada (`saed32rvt_tt1p05v25c`)

| Módulo | Clock Alvo (SDC) | Caminho Crítico | Setup WNS / Slack | Hold WNS | DRC (Max Trans / Cap) | Células Folha (Comb / Seq) | Cell Area ($\mu\text{m}^2$) | Design Area ($\mu\text{m}^2$) | Potência Estimada |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **`minisoc_top`** *(+2 black-boxes)* | `clk`: `0,50 ns`<br>`sys_clk`: `2,00 ns`<br>`spi_sclk`: `40,0 ns` | `1,96 ns`<br>`2,53 ns`<br>`0,10 ns` | `clk`: **`-1,51 ns`**<br>`sys_clk`: **`-0,60 ns`**<br>`spi_sclk`: **`+17,85 ns`** | **`0,00 ns`** | **0 / 0** (28.485 nets) | 27.542 (24.677 / **2.865**) | `74.971,46` | **`105.099,07`** ($0{,}105\text{ mm}^2$) | **`19,6 mW`** lógica digital*<br>(`13,6 mW` `u_aes` + `6,0 mW` `u_spi`) |
| **`minisoc_aes_top`** | `2,00 ns` (500 MHz) | `2,22 ns` | **`-0,25 ns`** | **`0,00 ns`** | **0 / 0** (26.445 nets) | 25.655 (23.341 / **2.314**) | `68.123,05` | `94.212,63` | `13,60 mW` (`5,28 mW` leak) |
| **`minisoc_aes_dp`** | `2,00 ns` (500 MHz) | `1,97 ns` | **`0,00 ns` (MET)** | **`0,00 ns`** | **0 / 0** (14.297 nets) | 14.021 (13.886 / **135**) | `30.171,72` | `40.084,88` | `4,52 mW` (`2,03 mW` leak) |
| **`minisoc_aes_key_exp`** | `2,00 ns` (500 MHz) | `1,97 ns` | **`0,00 ns` (MET)** | **`0,00 ns`** | **0 / 0** (7.459 nets) | 7.317 (5.903 / **1.414**) | `23.956,88` | `35.045,23` | `7,69 mW` (`2,35 mW` leak) |
| **`minisoc_spi`** | `clk_i`: `0,50 ns`<br>`spi_sclk_i`: `40,0 ns` | `0,57 ns`<br>`1,02 ns` | `clk_i`: **`-0,10 ns`**<br>`spi_sclk_i`: **`+38,95 ns`** | **`0,00 ns`** | **0 / 0** (1.527 nets) | 1.490 (971 / **519**) | `6.075,57` | `7.755,99` | `6,03 mW` (`0,64 mW` leak) |

> *Nota sobre potência no `minisoc_top_power.rpt`:* a macro *black-box* `u_pll` aparece com `551 mW` (`96,4%`) por ausência de modelo `.db` de potência da macro (atividade padrão de toggle aplicada na rede de saída `sys_clk_o`). A potência estimada real da lógica digital sintetizada (`u_aes` + `u_spi`) é **`~19,6 mW`**.

### 2.2 Integridade Estrutural (`check_design`)
- **0 erros** de síntese e **0 *latches* não intencionais** em todos os blocos.
- **0 violações de Hold** e **0 violações de DRC (`Max Transition` / `Max Capacitance`)** após a passada `compile_ultra -incremental -only_design_rule`.
- **2 *black-boxes* (`LINT-55`)** exatamente conforme planejado (`u_pll`, `u_mem`); **256 *feedthroughs* (`LINT-29`)** esperados em `ShiftRows`/`InvShiftRows`.

---

## 3. Análise de Caminhos Críticos e Construções Ineficientes

1. **Caminho Crítico em `clk` no `minisoc_top` (`1,96 ns`, slack `-1,51 ns` @ 2 GHz):**
   - **Caminho:** `u_spi/toggle_sync_ff2_q_reg` $\rightarrow$ `XOR2` $\rightarrow$ decodificador de endereço $\rightarrow$ `u_spi/rd_data_clk_q_reg[13]/D` (8 níveis).
   - **Causa raiz:** o `compile_ultra` sem `-no_autoungroup` dissolveu `u_spi` dentro de `minisoc_top`, elevando o *Wire Load Model* de `8000` (bloco pequeno, `0,57 ns` isolado) para `140000` (topo inteiro, `1,96 ns`). Somado a isso, a decodificação e escrita/leitura ocorriam em 1 único ciclo de `0,50 ns`.
2. **Caminho Crítico em `sys_clk` no `minisoc_top` (`2,53 ns`, slack `-0,60 ns` @ 500 MHz):**
   - **Caminho:** registradores do controlador `u_aes` (`blk_idx_q` em `ST_CHECK_NEXT` e `u_dp/state_q` atravessando `InvSubBytes` $\rightarrow$ `InvMixColumns` $\rightarrow$ `AddRoundKey`).
   - **Desempenho atual por divisor do PLL:** fecha com folga em **`/8` (`250 MHz`, `4,00 ns`, slack `+1,40 ns`)**, ficando `0,60 ns` acima do alvo de `/4` (`500 MHz`, `2,00 ns`) sob WLM `140000`.
3. **Construções Não Sintetizáveis / Ineficientes Identificadas:**
   - `minisoc_pll_mock` (modelo comportamental com LFSR e *clock gating* dividido) e `minisoc_memory` (array de 32 Kbit sem reset): corretamente isoladas como *black-boxes* (`LIM-PLL-01`, `LIM-MEM-01`).
   - Em `u_key_exp`, os 1.408 FFs de `round_keys_q[0..10]` consomem `7,23 mW` (`53%` da potência de `u_aes`) por permanecerem sob clock contínuo após os 10 ciclos iniciais de expansão.

---

## 4. Pontos a Investigar e Corrigir nos Constraints (SDC / Síntese)

O Design Compiler não sabe como a máquina de estados (FSM) funciona — por padrão, ele assume que **todo sinal muda a cada ciclo de clock**. Por isso, vale investigar os pontos abaixo em [`syn/minisoc_top.sdc`](../../syn/minisoc_top.sdc) e [`syn/synth_file.tcl`](../../syn/synth_file.tcl):

1. **Sinais de configuração estáticos (`decrypt_q`, `mode_q`, `iv_q` $\rightarrow$ `u_dp`):** o DC acha que esses sinais precisam atravessar o AES em 1 ciclo (`2 ns`), mas eles só mudam em `ST_IDLE` e só são usados pelo `u_dp` muitos ciclos depois ($\ge 16$). **Testar:** `set_multicycle_path -setup 2` / `-hold 1` para `u_aes/u_dp/*`.
2. **Contador de 64 bits (`ctr_q + 1`):** o somador de 64 bits não precisa fechar em 1 ciclo, pois só incrementa 1 vez por bloco e fica parado por $\ge 10$ ciclos antes de ser lido. **Testar:** `set_multicycle_path -setup 2` / `-hold 1` de `u_aes/ctr_q_reg*` para `u_aes/ctr_q_reg*` e `u_aes/u_dp/*`.
3. **Reset interno (`sys_rst_n`):** sai de um FF interno para ~2.300 FFs do AES, fazendo o DC inserir muitos buffers à toa. **Testar:** `set_ideal_network` em `rst_n` e `sys_rst_n`.
4. **Limite de *fanout* muito baixo (`set_max_fanout 16`):** obriga a criar várias camadas de buffers nos controles da FSM, somando atraso de fio. **Testar:** subir para `set_max_fanout 32` e deixar `set_max_transition 0.25` controlar a transição.
5. **Hierarquia (`-no_autoungroup`) e `clk` (`-0,04 ns`):** o `-no_autoungroup` global protege o `u_spi`, mas trava as otimizações internas do AES. **Testar:** trocar por `set_ungroup [get_cells u_spi] false` e dar peso maior (`group_path`) em `start_toggle_clk_q_reg` para usar células mais fortes (ou movê-lo para dentro de `u_spi`).

> **O que evitar:** não colocar *multicycle* em `start_toggle_clk_q_reg` (precisa fechar em 1 ciclo), não zerar `clock_uncertainty`, e lembrar que o laço real do AES tem limite físico em `~1,96 ns` em 32 nm RVT (viável para `/4` = `500 MHz`, mas não para `/2` ou `/1` sem pipeline/LVT).

---

## 5. Comandos de Execução

```bash
# Síntese do top-level integrado com SDC e black-boxes
make -f scripts/MakeFile synth_top

# Síntese de todos os blocos individuais
make -f scripts/MakeFile synth_all
```
