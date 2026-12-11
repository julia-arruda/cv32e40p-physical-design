# CV32E40P: síntese lógica, floorplan e placement

Projeto da trilha de Physical Design do **CI Expert/UFCG**.
Autoras: **Nayara Ramos Santos** e **Julia Santos Arruda**.

O design é o núcleo RISC-V [CV32E40P](https://github.com/openhwgroup/cv32e40p) da OpenHW Group (RTL em `rtl/`, licença Solderpad, ver `LICENSE` e `README_cv32e40p_openhw.md`).

| | |
|---|---|
| Ferramentas | Synopsys Fusion Compiler e Formality X-2025.06-SP3 |
| Tecnologia | SAED32 (32 nm), células RVT |
| Frequência | 200 MHz (5,0 ns) |
| Corners | ss0p95v125c, tt1p05v25c, ff1p16vn40c |

## Resultados

| Etapa | Resultado |
|---|---|
| Síntese lógica | 13.528 células, 46.836 µm²; setup SS +0,06 ns; 0 violações de hold, transição e capacitância |
| Formality (RTL × netlist) | Verification SUCCEEDED, 2.370 pontos |
| Floorplan | core de 273 × 273 µm; 377 pinos de I/O em M3–M6; anel e malha de alimentação M8/M9 de 2 µm, faixas M2 a cada 30 µm, trilhos M1 |
| Placement | ocupação de 66,4%; setup SS +0,04 ns / TT +0,89 ns; 0 erros de DRC na alimentação; legalidade OK; congestionamento 0,61% |
| Formality (netlist da síntese × do placement) | Verification SUCCEEDED, 2.370 pontos |

Detalhes das checagens: `rpt/checagens_fp_place/RESUMO.md`.
Histórico das decisões da síntese: `tool_data/fc/sintese/ALTERACOES_SINTESE.md`.

## Estrutura

```
constraints/            SDC (cv32e40p_core.sdc)
rtl/                    RTL do CV32E40P e flist.f
tool_data/fc/sintese/   init_design1.tcl, tech_setup1.tcl, scenarios1.tcl, sintese1.tcl
tool_data/fc/pnr/       floorplan.tcl, placement.tcl, checagens.tcl, abrir_gui.tcl
tool_data/fm/           fm_cv32e40p.tcl (RTL × netlist), fm_synth_vs_placement.tcl
tool_data/lm/           ndm_rvt_3pvt.tcl (biblioteca NDM com 3 PVTs)
rpt/                    relatórios (síntese, floorplan/, placement/, checagens_fp_place/, fm/, fm_placement/)
outputs/fc/             netlists, SDC, DEF e SVF
```

## Como rodar

O PDK SAED32 (`ref/`, `lef/`) **não está no repositório**, porque a licença não permite redistribuir. Os scripts esperam o PDK em `ref/` e usam caminhos absolutos (`PRJT_BASE` em `tool_data/fc/sintese/tech_setup1.tcl` e no início dos scripts de `pnr/` e `fm/`). Ajuste esses caminhos para o seu ambiente.

```
source <setup das ferramentas Synopsys>

# 1) Biblioteca NDM (Library Manager)
cd tool_data/lm/work && lm_shell -f ../ndm_rvt_3pvt.tcl

# 2) Init e síntese lógica
cd tool_data/fc/sintese/work
fc_shell -f run_init.tcl
fc_shell -f run_synth.tcl

# 3) Formality RTL × netlist
cd tool_data/fm/work && fm_shell -f ../fm_cv32e40p.tcl

# 4) Floorplan e placement (numa cópia da dlib da síntese)
mkdir -p tool_data/fc/pnr/work
cp -a tool_data/fc/sintese/work/cv32e40p.dlib tool_data/fc/pnr/work/
cd tool_data/fc/pnr/work
fc_shell -f run_floorplan.tcl
fc_shell -f run_placement.tcl
fc_shell -f ../checagens.tcl          # checagens (só leitura)
fc_shell -gui -f ../abrir_gui.tcl     # visualizar

# 5) Formality netlist da síntese × netlist do placement
cd tool_data/fm/work && fm_shell -f ../fm_synth_vs_placement.tcl
```

## Próxima etapa

CTS (`clock_opt`), partindo do bloco `cv32e40p_placement`. Pendências levantadas nas checagens:

- 1 violação de capacitância máxima de 0,15 fF (AND2X4, corner SS);
- definir a lista de células de CTS;
- margem de setup pequena no SS.
