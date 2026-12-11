# Alterações na síntese lógica do CV32E40P

**Projeto:** CI Expert/UFCG, trilha de Physical Design
**Ferramentas:** Fusion Compiler X-2025.06-SP3 e Formality X-2025.06-SP3
**PDK:** SAED32, células RVT
**Período das alterações:** 27/11/2026 a 28/11/2026

> **Atualização de 04/12/2026:** a síntese foi refeita a **200 MHz** (seção 9). As seções 1 a 8 descrevem a versão de 220 MHz, guardada em `backup_220MHz/`.

---

## 1. Resumo

| Item | Antes | Depois |
|---|---|---|
| Biblioteca de referência (NDM) | `saed32rvt_c.ndm` com 2 PVTs (ss, ff) | `saed32rvt_c_3pvt.ndm` com 3 PVTs (ss, tt, ff) |
| Corner TT | sem .db próprio (divergência de PVT, PVT-030) | `tt1p05v25c`, sem divergência |
| Arquivo de cenários usado | `scenarios.tcl` (antigo) | `scenarios1.tcl` |
| Frequência | 200 MHz (5,0 ns) | **220 MHz (4,545 ns)** |
| `compile_fusion` | até `logic_opto` | completo (até `final_opto`) |
| Violações de capacitância | 1.573 (200 MHz, fluxo antigo) | 0 (com ECO automático) |
| Setup (SS) | WNS −1,34 ns, 164 caminhos violando | WNS **+0,01 ns**, 0 violações |
| Hold (FF) | 0 violações | 0 violações |
| Formality | não executado | **Verification SUCCEEDED** |
| Estilo do design | plano (padrão) | plano (padrão, mantido) |

---

## 2. Arquivos novos

| Arquivo | Para que serve |
|---|---|
| `ref/DBs/saed32rvt_tt1p05v25c.db` | .db TT (1,05 V / 25 °C), copiado de `/Tools/PDK/SAED32/EDK_Digital/lib/stdcell_rvt/db_nldm/` |
| `tool_data/lm/ndm_rvt_3pvt.tcl` | Script do Library Manager que gera o NDM com 3 PVTs (adaptado do `ndm_std.tcl` do lab3) |
| `ref/CLIBs/saed32rvt_c_3pvt.ndm` | NDM gerado (PVTs `ss0p95v125c`, `tt1p05v25c`, `ff1p16vn40c`) |
| `tool_data/fm/fm_cv32e40p.tcl` | Script do Formality (RTL × netlist) |
| `rpt/fm/*.rpt` | Relatórios do Formality |
| `rpt/relatorio_completo_cv32e40p.rpt` | Todos os relatórios finais (síntese e Formality) em um único arquivo |
| `tool_data/fc/sintese_hierarquico/` | Teste com design hierárquico, guardado só como referência. **Não faz parte do fluxo.** |

## 3. Backups dos arquivos originais

| Backup | Original |
|---|---|
| `tool_data/fc/sintese/tech_setup1.tcl.bak` | `tech_setup1.tcl` antes da troca do NDM |
| `tool_data/fc/sintese/init_design1.tcl.bak` | `init_design1.tcl` antes das correções |
| `tool_data/fc/sintese/scenarios1.tcl.bak` | `scenarios1.tcl` original |
| `tool_data/fc/sintese/sintese1.tcl.bak` | `sintese1.tcl` antes do `compile_fusion` completo, do ECO e do SVF (já com a correção do `check_design`) |

Os scripts antigos (`tech_setup.tcl`, `init_design.tcl`, `scenarios.tcl` e `sintese.tcl`) não foram alterados.

---

## 4. Alterações em cada arquivo

### 4.1 `tech_setup1.tcl`: biblioteca de referência

```tcl
# antes
set REFERENCE_LIBRARY  [list $NDM_DIR/rvt_physical_only.ndm $NDM_DIR/saed32rvt_c.ndm]
# depois
set REFERENCE_LIBRARY  [list $NDM_DIR/rvt_physical_only.ndm $NDM_DIR/saed32rvt_c_3pvt.ndm]
```

**Motivo:** o `saed32rvt_c.ndm` só tinha as PVTs SS (0,95 V / 125 °C) e FF (1,16 V / −40 °C). Para o corner TT (1,05 V / 25 °C) a ferramenta usava a PVT mais próxima e avisava `PVT-030: 2 process number, 2 voltage mismatches`, com 13.304 células afetadas. Com isso, a análise do TT não era confiável.

### 4.2 `init_design1.tcl`

| Linha | Antes | Depois | Motivo |
|---|---|---|---|
| 71–81 | `rename set_dont_touch ...` e `proc set_dont_touch` | bloco comentado | O FC não permite renomear comandos nativos (`CMD-013: command cannot be renamed`), e o script parava. O `scenarios1.tcl` não usa `set_dont_touch`. |
| 84 | `source $SCRIPT_DIR/scenarios.tcl` | `source $SCRIPT_DIR/scenarios1.tcl` | O init carregava o arquivo de cenários **antigo**, que cria um segundo clock (`SYS_CLK` de 6,67 ns) e coloca o TT a 125 °C. |
| 87 | `check_design` | `if {[catch {check_design -checks dp_pre_floorplan} msg]} {...}` | Nesta versão o `-checks` é obrigatório (`CMD-007`). |
| 96 | `foreach s [all_scenarios]` | `foreach_in_collection s [all_scenarios]` | `all_scenarios` devolve uma coleção, e o `foreach` de Tcl não percorre coleções (`SEL-006`). |

### 4.3 `scenarios1.tcl`

**a) Label de processo em cada corner**

```tcl
array set PVT {
    ss {0.99 0.95 125 ss0p95v125c}
    tt {1.00 1.05 25  tt1p05v25c}
    ff {1.01 1.16 -40 ff1p16vn40c}
}
...
lassign $PVT($c) p v t lbl
set_process_number $p
set_process_label  $lbl
```

**Motivo:** o NDM novo identifica cada PVT por um label. Sem `set_process_label`, os três corners davam `PVT-030 (2 process label mismatches)`. Depois da mudança, os três ficaram com `PVT-032: no PVT mismatches`.

**b) Leitura do SDC**

```tcl
# antes
current_mode func
read_sdc $SDC
# depois
foreach s {func_ss func_tt func_ff} {
    current_scenario $s
    source $SDC
}
```

**Motivo:** o SDC usa comandos Tcl do FC, como `remove_from_collection`, que o `read_sdc` não aceita (`CMD-005: unknown command`).

**c) Função de cada cenário**

```tcl
set_scenario_status func_ss -active true -setup true  -hold false -leakage_power false -dynamic_power false
set_scenario_status func_ff -active true -setup false -hold true  -leakage_power false -dynamic_power false
set_scenario_status func_tt -active true -setup true  -hold true  -leakage_power true  -dynamic_power true
```

| Cenário | PVT | TLU+ | Verifica |
|---|---|---|---|
| `func_ss` | SS 0,95 V / 125 °C | Cmax | setup (pior caso lento) |
| `func_ff` | FF 1,16 V / −40 °C | Cmin | hold (pior caso rápido) |
| `func_tt` | TT 1,05 V / 25 °C | nominal | setup e hold (referência) e potência |

**Motivo:** antes, os três cenários verificavam setup e hold, inclusive o TT, que estava com a PVT errada. Agora cada cenário verifica a condição em que é o pior caso, e o TT faz a análise de potência.

### 4.4 `sintese1.tcl`

**a) SVF para o Formality** (logo depois do `open_block`)

```tcl
set_svf -append $OUT_DIR/${DESIGN}.svf
```

**Motivo:** o `set_svf` só existia no init, e o `sintese1.tcl` roda em outra sessão. Por isso, as otimizações do `compile_fusion` não eram registradas no SVF. Sem elas, o Formality falhava com 20 pontos falhando, 2.325 não verificados e 1.297 sem par. O SVF passou de 212 KB para 393 KB.

**b) `compile_fusion` completo**

```tcl
# antes
compile_fusion -from logic_opto -to logic_opto
# depois
compile_fusion -from logic_opto
```

**Motivo:** as etapas seguintes (`initial_place`, `initial_drc`, `initial_opto`, `final_place` e `final_opto`) corrigem as regras de projeto e fazem otimização de timing mais forte. No teste a 200 MHz, as violações de capacitância caíram de 1.443 para 2 e o setup passou de −0,51 ns para +0,07 ns.

**c) ECO automático de capacitância** (depois das tie cells, antes dos relatórios)

O procedimento `eco_fix_max_cap` lê o `report_constraint -max_capacitance`, encontra a célula que dirige cada net com violação e a troca pela próxima versão mais forte da mesma função (por exemplo, X1 por X2). Ele repete até 3 vezes.

**Motivo:** depois do `compile_fusion`, sobravam 3 violações mínimas, de 8,01 pF para um limite de 8,00 pF. O laço não depende dos nomes das células, que mudam a cada síntese. Na execução final ele trocou:

```
core_i/A20344                OA21X1_RVT  -> OA21X2_RVT
core_i/A21962                AND2X1_RVT  -> AND2X2_RVT
core_i/id_stage_i/ctmi_32617 AO221X1_RVT -> AO221X2_RVT
```

O custo foi de +0,77 µm² de área, sem mudança no timing.

**d) `check_design`** (no fim do script)

```tcl
if {[catch {check_design -checks pre_placement_stage} msg]} { puts "AVISO: check_design: $msg" }
```

**Motivo:** o `-checks` é obrigatório nesta versão.

### 4.5 `constraints/cv32e40p_core.sdc`

| Variável | Original | Atual |
|---|---|---|
| `clock_period` | 5.0 (200 MHz) | **4.545 (220 MHz)** |

**Motivo:** a frequência foi para 220 MHz porque essa é a meta do projeto.

### 4.6 `tool_data/fm/fm_cv32e40p.tcl` (novo)

- **Referência:** o RTL, lido do mesmo `flist.f` e com os mesmos includes do `init_design1.tcl`.
- **Implementação:** `outputs/fc/cv32e40p_syn.v`, com a biblioteca `saed32rvt_ss0p95v125c.db` e o SVF `outputs/fc/cv32e40p.svf`.
- **Opção `set_app_var hdlin_error_on_mismatch_message false`:** o RTL do CV32E40P tem 33 `unique case` com itens que podem se sobrepor (`FMR_ELAB-116`, por exemplo em `cv32e40p_fifo.sv:119` e `cv32e40p_controller.sv:543`), e por padrão o Formality trata isso como erro. O FC interpreta esses casos da mesma forma.

---

## 5. Testes que não entraram no fluxo

| Teste | Resultado | Decisão |
|---|---|---|
| Trocar o .db SS por `ss0p7v125c` (sugestão de outro grupo) | Setup muito pior: `clk_i` −5,79 ns, 1.038 caminhos violando, cerca de 93 MHz | Descartado. A 0,70 V as células são mais lentas. |
| Design hierárquico (`compile.flow.autoungroup false`) | Também fecha: pior slack +0,01 ns, 55 blocos hierárquicos, +0,8 % de área | Mantido o design **plano**, por decisão do grupo. O teste ficou em `tool_data/fc/sintese_hierarquico/`. |

---

## 6. Resultado final (220 MHz, design plano)

### Timing (`rpt/qor.rpt`)

| Grupo de caminhos | Setup `func_ss` | Setup `func_tt` | Hold `func_ff` | Hold `func_tt` |
|---|---|---|---|---|
| in2reg | +0,70 | +1,39 | 0 viol. | 0 viol. |
| reg2out | +0,12 | +1,46 | 0 viol. | 0 viol. |
| in2out | **+0,01** | +0,78 | 0 viol. | 0 viol. |
| clk_i | +0,03 | +1,86 | 0 viol. | 0 viol. |

Pior caminho de setup: `rst_ni` → latch `register_file_i/mem_reg[18][6]` (transparente) → `instr_addr_o[14]`, com +0,01 ns.
Pior caminho de hold: `alu_div_i/Cnt_DP_reg[0]` → o mesmo registrador, com +0,07 ns no FF.

### Área, células e regras de projeto

| | |
|---|---|
| Células | 13.621 (1.749 buffers e inversores, 2.257 flip-flops) |
| Área | 46.630,09 µm² |
| Violações de capacitância / transição | 0 / 0 |
| Clock gating | 2 clock gates do RTL, 1.229 registradores controlados (99,76 %) |

### Potência (atividade padrão, sem SAIF; serve só para comparar corners)

| Corner | Total | Leakage |
|---|---|---|
| SS | 136 mW | 2,5 mW |
| TT | 169 mW | 4,7 mW |
| FF | 291 mW | 91 mW |

### Formality (`rpt/fm/status.rpt`)

```
Verification SUCCEEDED
 2370 Passing compare points (113 portas, 1232 DFF, 1025 latches)
 0 Failing, 0 Aborted
 SVF: 619 orientações aceitas, 0 rejeitadas
 1025 sem par (só no RTL): 1024 mem_fp[*][*] (FP regfile, FPU=0) + 1 aligner_ready_q_reg
```

### Saídas para a etapa física (`outputs/fc/`)

- `cv32e40p_syn.v`: netlist
- `cv32e40p_syn.sdc`: restrições
- `cv32e40p.svf`: guia para o Formality

---

## 7. Pendências e riscos

1. **A folga de setup no SS é mínima** (+0,01 ns). Na etapa física, com floorplan, árvore de clock e roteamento, devem aparecer violações.
2. **Não houve floorplan.** O `compile_fusion` completo posicionou as células só por estimativa (aviso `LGL-397: No site rows found in floorplan`).
3. **Aviso de RTL:** os `unique case` com itens sobrepostos vêm do RTL original e podem fazer um simulador se comportar diferente da síntese.
4. **A potência é só uma estimativa**, sem SAIF de simulação.

---

## 8. Como rodar o fluxo

```bash
source /Tools/synopsys-scripts/snps.sh          # licenças Synopsys

# (uma vez) gerar o NDM com 3 PVTs
cd tool_data/lm/work && lm_shell -f ../ndm_rvt_3pvt.tcl

# síntese
cd tool_data/fc/sintese/work
fc_shell     # source ../init_design1.tcl
             # (nova sessão) source ../tech_setup1.tcl ; source ../sintese1.tcl

# equivalência
cd tool_data/fm/work && fm_shell -f ../fm_cv32e40p.tcl
```

---

## 9. Mudança para 200 MHz (04/12/2026)

**Pedido:** a síntese lógica precisa ser feita a 200 MHz.

**O que mudou:** só o `clock_period` no `constraints/cv32e40p_core.sdc` (4.545 → **5.0**). Os scripts não mudaram.

**Backups da versão de 220 MHz:**

| Backup | Conteúdo |
|---|---|
| `backup_220MHz/outputs_fc/` | netlist, SDC exportado e SVF |
| `backup_220MHz/rpt/` | todos os relatórios (síntese e Formality) |
| `backup_220MHz/cv32e40p.dlib/` | biblioteca do design (blocos `_init` e `_synth`) |

**Logs:** `tool_data/fc/sintese/work/fc_init_200MHz.log`, `fc_synth_200MHz.log` e `tool_data/fm/work/fm_200MHz.log`.

### Resultado (200 MHz × 220 MHz)

| | 220 MHz | **200 MHz** |
|---|---|---|
| Setup `func_ss`: pior folga | +0,01 ns (in2out) | **+0,06 ns** (reg2out) |
| Setup `func_ss` por grupo (in2reg / reg2out / in2out / clk_i) | +0,70 / +0,12 / +0,01 / +0,03 | +1,00 / +0,06 / +0,22 / +0,08 |
| Setup `func_tt` (pior grupo) | +0,78 ns | +0,90 ns |
| Hold (`func_ff` e `func_tt`) | 0 violações | 0 violações |
| Violações de capacitância / transição | 0 / 0 | 0 / 0 |
| Células trocadas pelo ECO de capacitância | 3 | 5 |
| Células | 13.621 | 13.528 |
| Buffers e inversores | 1.749 | 1.791 |
| Flip-flops | 2.257 | 2.257 |
| Área | 46.630 µm² | 46.836 µm² |
| Potência total SS / TT / FF | 136 / 169 / 291 mW | 124 / 154 / 272 mW |
| Formality | SUCCEEDED (2.370 pontos) | **SUCCEEDED (2.370 pontos, 0 falhando)** |

Pior caminho de setup no SS: `core_i/id_stage_i/alu_operand_b_ex_o_reg[8]` → `instr_addr_o[11]` (+0,06 ns).

**Observações:**
- A folga é maior, mas continua pequena, principalmente nos caminhos que vão até as saídas OBI.
- A área ficou praticamente igual: +0,4 %, dentro da variação normal entre execuções.
- A potência caiu cerca de 9 %, proporcional à frequência, porque a estimativa usa atividade padrão.

## 10. RTL dentro do projeto (04/12/2026)

**Problema:** a `rtl/flist.f` apontava, com caminhos absolutos, para pastas fora do projeto: 125 arquivos em `~/Downloads/cv32e40p-master/FC-Synthesis_2023.12-SP5/lab3_compile/rtl/` e o `cv32e40p_clock_gate.sv` em `~/hands_on/cv32e40p-master/...`. Nenhum arquivo do `rtl/` local era usado. Se essas pastas fossem movidas ou apagadas, a síntese quebraria.

**O que foi feito:**
- Os dois arquivos que faltavam ou eram diferentes foram copiados para `rtl/`:
  - `cv32e40p_clock_gate.sv`, que não existia.
  - `cv32e40p_register_file_latch.sv`. A versão sintetizada usa `mem[0] <= '0;` e a local antiga usava `mem[0] = '0;`.
- A `rtl/flist.f` agora usa caminhos **relativos** a `rtl/`, por exemplo `cv32e40p_core.sv`.
- O `init_design1.tcl` e o `fm_cv32e40p.tcl` resolvem caminho relativo como `$RTL_DIR/<arquivo>`. Caminhos absolutos continuam funcionando.
- Backups com o sufixo `.antes_rtl_local`: `rtl/flist.f`, `rtl/cv32e40p_register_file_latch.sv`, `init_design1.tcl` e `fm_cv32e40p.tcl`.

**Validação:**
- Os 126 arquivos da lista são idênticos, byte a byte, aos que foram sintetizados.
- O `init_design1.tcl` foi rodado numa pasta temporária: lê os 126 arquivos do `rtl/` local, com 0 erros.
- O Formality comparou o RTL local com a netlist de 200 MHz já existente: SUCCEEDED, 2370 pontos.
- Como o RTL é o mesmo, a netlist e os relatórios de 200 MHz continuam válidos e não precisam ser refeitos.
