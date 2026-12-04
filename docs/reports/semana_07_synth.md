# Relatório de Síntese Lógica — Semana 7 (Baseline `rtl-v1.0`)

**Data:** 04/12/2026  
**Autor:** Daniel Lima Neto  
**Ferramenta:** Synopsys Design Compiler `X-2025.06-SP2` (`compile_ultra`)  
**Biblioteca:** `saed32rvt_tt1p05v25c` (`saed32rvt_tt1v25c.db` — 32 nm RVT, $V_{DD} = 1{,}05\text{ V}$, $T = 25\,^\circ\text{C}$)

---

## 1. Resumo Consolidado dos Resultados de Síntese

Foram sintetizados os três principais blocos RTL do MiniSoC AES (`minisoc_spi`, `minisoc_aes_dp` e `minisoc_aes_top`) utilizando o script [`syn/synth_file.tcl`](../../syn/synth_file.tcl).

| Métrica | `minisoc_spi` | `minisoc_aes_dp` | `minisoc_aes_top` |
| :--- | :---: | :---: | :---: |
| **Clock Alvo (SDC)** | `clk_i`: 2,0 GHz (`0,50 ns`)<br>`spi_sclk_i`: 25 MHz (`40,00 ns`) | `clk_i`: 500 MHz (`2,00 ns`) | `clk_i`: 500 MHz (`2,00 ns`) |
| **Caminho Crítico** | `clk_i`: `0,57 ns` (7 níveis)<br>`spi_sclk_i`: `1,02 ns` (9 níveis) | `1,97 ns` (25 níveis) | `2,43 ns` (13 níveis) |
| **Setup WNS / Slack** | `clk_i`: **`-0,10 ns` (VIOLATED)**<br>`spi_sclk_i`: **`+38,95 ns` (MET)** | **`0,00 ns` (MET)** | **`-0,46 ns` (VIOLATED)** |
| **Setup TNS / Caminhos Violados** | `-19,22 ns` / 364 caminhos | **`0,00 ns` / 0 caminhos** | `-175,24 ns` / 997 caminhos |
| **Hold WNS / Violações** | **`0,00 ns` / 0** | **`0,00 ns` / 0** | **`0,00 ns` / 0** |
| **Design Rules (Max Trans / Cap)** | **0 / 0** (1.522 nets) | **0 / 0** (14.293 nets) | **0 / 0** (25.953 nets) |
| **Células Folha (Comb / Seq)** | 1.485 (966 / **519 FFs**) | 14.017 (13.882 / **135 FFs**) | 25.172 (22.858 / **2.314 FFs**) |
| **Cell Area ($\mu\text{m}^2$)** | `6.065,40` | `30.163,84` | `66.969,99` |
| **Net Area ($\mu\text{m}^2$)** | `1.715,64` | `9.956,78` | `25.980,07` |
| **Design Area Total ($\mu\text{m}^2$)** | **`7.781,04`** ($0{,}0078\text{ mm}^2$) | **`40.120,62`** ($0{,}0401\text{ mm}^2$) | **`92.950,06`** ($0{,}0930\text{ mm}^2$) |
| **Potência Total** | — | **`4,52 mW`** (`2,03 mW` leak) | **`13,70 mW`** (`5,68 mW` leak) |
| **Tempo de Compilação (CPU)** | `25,11 s` | `131,01 s` | `184,44 s` |

---

## 2. Pontos que Já Estão Muito Bons (Pontos Fortes)

1. **Integridade Estrutural e Sintetizabilidade do RTL (100% limpo):**
   - **0 erros** de `analyze`, `elaborate` e `link`; **0 *latches* inferidos**; **0 laços combinacionais**.
   - Todos os avisos de `check_design` são esperados e benignos (`LINT-29` nos 256 bits de `ShiftRows`/`InvShiftRows`, que são permutações puras de fios, e `LINT-1` de bits reservados removidos na otimização).
2. **Zero Violações de Hold e de Regras Elétricas (DRC):**
   - Nos 3 blocos sintetizados: **`Hold WNS = 0,00 ns`**, **`Max Transition = 0`** e **`Max Capacitance = 0`** sobre mais de 41 mil redes totais.
3. **Datapath AES-128 (`minisoc_aes_dp`) Fechado em 500 MHz (`WNS = 0,00 ns`):**
   - Uma rodada completa do caminho inverso (`InvSubBytes` $\rightarrow$ `InvMixColumns` $\rightarrow$ `AddRoundKey`, 25 níveis lógicos) fechou em **`1,97 ns`** na biblioteca `RVT` (`1,05 V`), validando a eficiência da arquitetura iterativa de 128 bits.
4. **Domínio `spi_sclk_i` com Margem Enorme (`+38,95 ns`):**
   - O lado serial do `minisoc_spi` fechou em **`1,02 ns`** ($\approx 980\text{ MHz}$), quase **40$\times$ mais rápido** que o requisito máximo de `25 MHz` (`REQ-SPI-01`).
5. **Fidelidade Exata de Área Sequencial à Microarquitetura:**
   - As contagens de flip-flops mapeados (`135` em `minisoc_aes_dp`, `519` em `minisoc_spi` e `2.314` em `minisoc_aes_top`, dos quais `1.408` são `round_keys_q[0..10]`) correspondem exatamente ao dimensionamento do Documento de Microarquitetura.
6. **Operação Garantida no Divisor `/8` (`250 MHz`) para `minisoc_aes_top`:**
   - A frequência máxima atingida já na primeira passada (`411 MHz`, $2{,}43\text{ ns}$) supera com ampla folga o modo `/8` (`250 MHz`, $4{,}00\text{ ns}$) especificado no *Block Guide*.

---

## 3. Pontos a Melhorar (Violações Observadas)

| Bloco | Situação da Violação | Resumo |
| :--- | :--- | :--- |
| **`minisoc_aes_top`** | **Setup violado em `500 MHz` (divisor `/4`, $T = 2{,}00\text{ ns}$)** | O circuito atingiu até **`~411 MHz`** ($2{,}43\text{ ns}$), gerando violação de **`-0,46 ns`** no alvo de `500 MHz` (`/4`), enquanto no divisor **`/8` (`250 MHz`, $4{,}00\text{ ns}$)** opera com folga. |
| **`minisoc_spi`** | **Setup violado em `2,0 GHz` (domínio `clk_i`, $T = 0{,}50\text{ ns}$)** | O domínio de controle atingiu **`~1,75 GHz`** ($0{,}57\text{ ns}$), gerando violação de **`-0,10 ns`** no alvo de `2,0 GHz`; já no domínio serial **`spi_sclk_i` (`25 MHz`)** fechou com ampla folga (`+38,95 ns`). |
| **`minisoc_aes_top` (`u_key_exp`)** | **Potência concentrada no banco de subchaves (`52,1%`)** | O bloco `u_key_exp` consumiu **`7,11 mW`** dos `13,70 mW` totais do `minisoc_aes_top`, por manter os 1.408 flip-flops das 11 subchaves sob clock contínuo. |

---

## 4. Conclusão

A síntese física na biblioteca **`saed32rvt_tt1p05v25c`** comprova que o baseline **`rtl-v1.0`** é **estruturalmente limpo, 100% sintetizável e livre de violações elétricas ou de Hold**. O `minisoc_aes_dp` já fecha **500 MHz (`WNS = 0,00 ns`)**, e os dois pontos de melhoria de setup (`-0,10 ns` em `minisoc_spi` @ 2 GHz e `-0,46 ns` em `minisoc_aes_top` @ 500 MHz) têm causas raiz claramente mapeadas (`fanout` elevado e ausência de 1 estágio de pré-decodificação/clock-gating), com correções diretas e de baixo risco para as próximas semanas.
