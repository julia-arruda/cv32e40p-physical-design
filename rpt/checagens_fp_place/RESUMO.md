# Checagens de floorplan e placement do CV32E40P (10/12/2026)

Blocos verificados: `cv32e40p_floorplan` e `cv32e40p_placement`, de `tool_data/fc/pnr/work/cv32e40p.dlib`. As checagens rodaram numa cópia, só para leitura.

## Passou

| Checagem | Relatório | Resultado |
|---|---|---|
| Pinos de I/O (camada, espaçamento, curto, faltando) | fp_02 | 0 violações; 377 pinos: 93 à esquerda, 95 à direita, 94 embaixo, 95 em cima |
| check_design do floorplan | fp_01 | 0 erros |
| Conectividade da alimentação (floorplan e placement) | fp_05, pl_15 | 0 fios, vias, células ou terminais flutuantes; VDD e VSS com 4 terminais cada |
| DRC da alimentação | fp_06, pl_16 | 0 erros |
| Vias de alimentação faltando | fp_07, pl_17 | 0 |
| Legalidade (sobreposição, site, orientação, bloqueio) | pl_01 | 0 |
| check_design pré-CTS | pl_02 | 0 erros (só avisos, ver abaixo) |
| Células não posicionadas | pl_21 | 0 |
| Tie cells | pl_20 | tie_port_0 e tie_port_1 (TIEL_RVT) geram instr_addr_o[1:0]; nenhuma porta de sinal em rede de alimentação |
| Setup (SS / TT) | pl_05, pl_06 | +0,04 ns / +0,89 ns, sem caminhos violando |
| Hold | pl_07 | 0 violações (clock ideal) |
| Transição máxima | pl_08 | 0 |
| Congestionamento | pl_11 | 0,61% dos GRCs com overflow |
| Roteabilidade | pl_10 | sem violação de grade; 2 pinos M1 fora da trilha (aviso) |
| Curto em VDD/VSS (check_lvs) | pl_18 | 0 curtos |
| Equivalência lógica (netlist da síntese x do placement) | ../fm_placement/ | Verification SUCCEEDED: 2370 pontos, 0 falhando |

## Avisos esperados

| Aviso | Qtd. | Explicação |
|---|---|---|
| DCHK-016: porta sem conexão | 216 | Entradas que o núcleo não usa nesta configuração: bits de irq_i, boot_addr_i[1:0], mtvec_addr_i[7:0], pulp_clock_en_i, e as portas internas da APU/FPU (FPU desativada). Vêm do RTL e da síntese. |
| DCHK-004: pino hierárquico sem driver/carga | 67 | Mesma origem: interface da APU/FPU desativada. |
| TCK-001: saída sem restrição | 2 | instr_addr_o[1:0] são constantes 0 (case constant). |
| DCHK-082: bloqueio parcialmente fora do core | 18 | Os bloqueios sob os straps M2 seguem o strap até o anel e passam um pouco da borda do core. Não tem efeito. |
| DCHK-105 / DCHK-104 | 44 / 6 | Informações do arquivo de tecnologia e camadas sem alimentação. Sem efeito. |
| DFT-011: sem cadeia de scan | 2 | O design não tem scan; o placement continua por causa do place.coarse.continue_on_missing_scandef. |

## Pendências

1. **Capacitância máxima: 1 violação.** core_i/A18310 (AND2X4_RVT): 32,15 fF contra o limite de 32 fF, só no corner SS. Não existe AND2 maior na biblioteca. Deve ser resolvida com buffer na otimização pós-CTS (clock_opt).
2. **check_lvs aponta "open" em VSS.** As 50 regiões listadas ficam todas dentro de células SDFFARX1_RVT. Na LEF, o pino VSS dessa célula tem um formato em camada CO (contato) no interior da célula. O roteador não tem contact code para CO (aviso ZRT-022), então não liga esse formato ao M1 e o conta como componente separado. É uma limitação do modelo da biblioteca, não uma abertura física: check_pg_connectivity dá 0 células flutuantes. A confirmação definitiva é o LVS de signoff com o IC Validator, depois do roteamento.
3. **Preparar a CTS.** O check_design avisa (CTS-008) que 14 células de clock estão com dont_use/dont_touch. Antes do clock_opt, é preciso definir a lista de células de CTS (set_lib_cell_purpose -include cts).
4. **Margem de setup baixa no SS: +0,04 ns.** Acompanhar depois da CTS, quando o clock deixa de ser ideal.

## Observações

- O clock core_i/clk tem fanout de 1136, saindo do clock gate. A CTS vai montar a árvore a partir daí.
- Clock gating: 2 clock gates do RTL cobrem 1229 de 1232 registradores (99,8%).
- IR drop: não há ferramenta formal no servidor (o RedHawk não está instalado). A estimativa analítica está nos comentários do floorplan.tcl: cerca de 3,9% no TT e 5,6% no FF, somando VDD e VSS.
