# Relatório Semanal 07 — Integração do Top-Level e RTL v1.0

**Data de entrega:** 04/12/2026  
**Tag de release:** `rtl-v1.0`  
**Autor:** Daniel Lima Neto  

---

## 1. Resumo das Atividades Realizadas

1. **Integração do Top-Level (`rtl/minisoc_top.sv`):**
   - Criação do módulo [`minisoc_top.sv`](../../rtl/minisoc_top.sv) conectando os quatro blocos funcionais ([`minisoc_spi.sv`](../../rtl/minisoc_spi/minisoc_spi.sv), [`minisoc_pll_mock.sv`](../../rtl/minisoc_pll/minisoc_pll_mock.sv), [`minisoc_aes_top.sv`](../../rtl/minisoc_aes/minisoc_aes_top.sv) e [`minisoc_memory.sv`](../../rtl/minisoc_mem/minisoc_memory.sv)).
   - Exposição exata dos quatro grupos de interface de topo definidos na Seção 3 do *Block Guide*:
     - **CLK:** `clk` (2 GHz always-on)
     - **RESET:** `rst_n` (ativo em nível baixo)
     - **SPI:** `spi_sclk`, `spi_cs_n`, `spi_mosi`, `spi_miso`
     - **MEMORY DATA:** `mem_clk`, `mem_i_data[31:0]`, `mem_i_wr_en`, `mem_i_addr[9:0]`, `mem_o_data[31:0]`

2. **Sequência de Reset do Domínio do Sistema (Seção 4.2):**
   - Implementação do sincronizador de reset **AADS (*Asynchronous Assert, Synchronous Deassert*)** de 4 estágios (`sys_rst_sync_q[3:0]`) em `minisoc_top.sv`:
     - `sys_rst_async_n = rst_n & pll_locked`: mantém o domínio `sys_clk` assincronamente em reset enquanto `rst_n = 0` ou enquanto o PLL não estiver travado (`pll_locked = 0`).
     - Após `pll_locked` subir para `1` e `sys_clk` ser liberado, `sys_rst_n` é liberado sincronamente após 4 bordas de subida de `sys_clk`, garantindo inicialização determinística sem violação de *recovery/removal*.

3. **Teste de Ponta a Ponta — Modelo de Programação de 14 Passos (`tb/minisoc_top_tb.sv`):**
   - Desenvolvimento do testbench integrado [`minisoc_top_tb.sv`](../../tb/minisoc_top_tb.sv) instanciando exclusivamente `minisoc_top` pelos seus pinos externos e executando todos os **14 passos da Seção 9** (carga na memória $\rightarrow$ configuração SPI $\rightarrow$ habilitação e *polling* do PLL $\rightarrow$ posse `MEM_SEL_AES=1` $\rightarrow$ `START=1` $\rightarrow$ *polling* `DONE=1` $\rightarrow$ devolução `MEM_SEL_AES=0` $\rightarrow$ leitura e comparação com o modelo Python):
     - **`TEST 1`:** Leitura de `VERSION = 32'h0001_0000` via SPI em bootstrap.
     - **`TEST 2`:** Fluxo completo **ECB** (4 blocos, PLL `/4` = 500 MHz, cifragem + decriptação *in-place*).
     - **`TEST 3`:** Fluxo completo **CBC** (4 blocos, PLL `/8` = 250 MHz, cifragem + decriptação *in-place*).
     - **`TEST 4`:** Fluxo completo **CTR** (4 blocos, PLL `/2` = 1000 MHz, cifragem + decriptação *in-place*).
     - **`TEST 5`:** Configuração inválida via SPI (`NUM_BLOCKS = 0`, `MODE = 3'b110`) sinalizando `ERROR = 1` em `AES_STATUS` + recuperação limpa em `/1` (2 GHz).

---

## 2. Análise de Clock-Domain Crossing (CDC)

| Fronteira de Clock | Sinais Envolvidos | Mecanismo Implementado | Justificativa Técnica |
| :--- | :--- | :--- | :--- |
| **`spi_sclk` ($\le 25\text{ MHz}$) $\rightarrow$ `clk` ($2\text{ GHz}$)** | Frame SPI de 40 bits (`rx_frame_captured_q[39:0]`) e evento de frame válido | **Toggle Synchronizer** (`rx_toggle_q` $\rightarrow$ 2-FF sync + detector XOR `frame_valid_clk`) + barramento estático | O evento de 1 borda de `spi_sclk` cruza com segurança para `clk`; o barramento de 40 bits permanece estável por $\ge 3200$ ciclos de `clk` antes do próximo frame. |
| **`clk` ($2\text{ GHz}$) $\rightarrow$ `spi_sclk` ($\le 25\text{ MHz}$)** | Dado de leitura (`rd_data_clk_q[31:0]`) | **Captura Estática em 2 Transações** (leitura + `NOP 0x3F`) | `rd_data_clk_q` estabiliza em $\le 3$ ciclos de `clk` ($1{,}5\text{ ns}$) após a 1ª transação e fica estável por $\ge 320\text{ ns}$ antes de ser deslocado na 8ª borda de descida da 2ª transação. |
| **`clk` ($2\text{ GHz}$) $\rightarrow$ `sys_clk` ($250\text{ MHz}..2\text{ GHz}$)** | Pulso de comando `aes_start_clk` | **Toggle Synchronizer** (`start_toggle_clk_q` $\rightarrow$ 2-FF sync + XOR edge detect `aes_start_sys`) | Um pulso de 1 ciclo de `clk` ($0{,}5\text{ ns}$) seria perdido pelos divisores `/2`, `/4` e `/8` de `sys_clk`; a sincronização por toggle garante captura determinística de 1 ciclo de `sys_clk` em qualquer divisor. |
| **`clk` $\rightarrow$ `sys_clk` (Configuração)** | `cfg_key`, `cfg_iv`, `cfg_counter`, `cfg_num_blocks`, `cfg_mode`, `cfg_decrypt` | **Barramento Quasi-Estático** | Programados via SPI nos Passos 3–7 e mantidos imóveis antes do disparo de `START` no Passo 11. |
| **`sys_clk` $\rightarrow$ `clk`** | `aes_busy`, `aes_done`, `aes_error`, `aes_blocks_done[8:0]` | **Sincronizador de 2 Flip-Flops** no domínio `clk` (2 GHz) | Elimina metaestabilidade na leitura de `AES_STATUS`; `aes_done` é *sticky* e `aes_blocks_done` estabiliza 1 ciclo antes de `aes_done = 1`, garantindo leitura coerente via SPI. |
| **`mem_clk` ($\le 200\text{ MHz}$) $\times$ `sys_clk`** | Porta única da SRAM `minisoc_memory` | **Exclusão Mútua (`MEM_SEL_AES`, `REQ-MEM-03`)** | Os domínios nunca acessam a SRAM simultaneamente; a troca de `MEM_SEL_AES` ocorre com o AES ocioso e sem operação externa ativa. |

---

## 3. Resultados da Simulação de Ponta a Ponta (`minisoc_top_tb.sv` — Synopsys VCS)

A simulação integrada no Synopsys VCS encerrou em `254632250 ps` (`254,63225 µs`) com **0 erros e 16/16 verificações aprovadas (`OVERALL RESULT: PASS`)**, percorrendo todo o fluxo de 14 passos da Seção 9 nos quatro divisores do PLL:

| Caso de Teste | Divisor PLL | Blocos / Modo | `AES_STATUS` Lido via SPI | Resultado |
| :--- | :---: | :---: | :---: | :---: |
| **`TEST 1` — Bootstrap SPI** | Desabilitado | Leitura `VERSION` (`0x0D`) | `VERSION = 32'h00010000` | **PASS** |
| **`TEST 2` — Fluxo 14 Passos ECB** | `/4` (500 MHz) | 4 blocos (`ENC` + `DEC`) | `32'h00000022` (`BLOCKS_DONE=4`, `DONE=1`, `ERR=0`) | **PASS (4/4)** |
| **`TEST 3` — Fluxo 14 Passos CBC** | `/8` (250 MHz) | 4 blocos (`ENC` + `DEC`) | `32'h00000022` (`BLOCKS_DONE=4`, `DONE=1`, `ERR=0`) | **PASS (4/4)** |
| **`TEST 4` — Fluxo 14 Passos CTR** | `/2` (1000 MHz) | 4 blocos (`ENC` + `DEC`) | `32'h00000022` (`BLOCKS_DONE=4`, `DONE=1`, `ERR=0`) | **PASS (4/4)** |
| **`TEST 5` — Erro SPI e Recuperação** | `/4` $\rightarrow$ `/1` (2 GHz) | `NUM_BLOCKS=0`, `MODE=110` $\rightarrow$ `ECB 1 blk` | `32'h00000004` (`ERR=1`) $\rightarrow$ `32'h0000000a` (`BLOCKS_DONE=1`, `DONE=1`) | **PASS (1/1)** |

## 4. Relatório de Lint, Ondas e Entrega (`rtl-v1.0`)

**Comandos de execução no servidor Synopsys:**
```bash
# 1. Lint completo de todo o RTL v1.0 + minisoc_top_tb.sv (0 erros / 0 warnings esperados)
make -f scripts/MakeFile lint_w07

# 2. Simulação de ponta a ponta (14 passos)
make -f scripts/MakeFile run_w07

# 3. Abrir ondas integradas no Synopsys Verdi
make -f scripts/MakeFile wave_w07

# 4. Criar a tag de entrega rtl-v1.0 após validar lint e simulação
git tag -a rtl-v1.0 -m "MiniSoC AES RTL v1.0 - Top-level integrado e validado"
```
