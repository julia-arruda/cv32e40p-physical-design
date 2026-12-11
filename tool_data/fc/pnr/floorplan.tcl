# FLOORPLAN - CV32E40P
# NAYARA RAMOS E JÚLIA ARRUDA | NDM RVT
# Rodar em tool_data/fc/pnr/work:  fc_shell -f ../floorplan.tcl | tee fc_floorplan.log
# Usa uma cópia da dlib da síntese (pnr/work/cv32e40p.dlib); a síntese não é alterada.
# Adaptado de physical_design_juliaArruda/tool_data/icc2/floorplan.tcl

source /home/julia.arruda/Downloads/hands_on1/cv32e40p-master/tool_data/fc/sintese/tech_setup1.tcl

set PREV_STAGE   "synth"
set STAGE        "floorplan"
set STAGE_RPT    "$RPT_DIR/$STAGE"
file mkdir $STAGE_RPT

## Parâmetros do floorplan
set CORE_UTIL    0.625       ;# ocupação do core inteiro; descontados os bloqueios sob
                             ;# os straps M2 (~4%), a ocupação real fica em ~65%
set SIDE_RATIO   {1 1}       ;# core quadrado
set CORE_OFFSET  20          ;# µm entre o core e a borda (espaço do anel de alimentação)

open_lib $DESIGN_LIBRARY
copy_block -from ${DESIGN}_${PREV_STAGE} -to ${DESIGN}_${STAGE} -force
current_block ${DESIGN}_${STAGE}
link_block

# SVF separado, para não alterar o SVF da síntese usado no Formality
set_svf $OUT_DIR/${DESIGN}_pnr.svf

###############################################################################
# 1) Floorplan
###############################################################################
initialize_floorplan -core_utilization $CORE_UTIL -side_ratio $SIDE_RATIO \
                     -core_offset $CORE_OFFSET -shape R -orientation N

###############################################################################
# 2) Pinos de I/O nas quatro bordas, em metais intermediários
###############################################################################
set_block_pin_constraints -self -allowed_layers {M3 M4 M5 M6} -sides {1 2 3 4}
place_pins -self
check_pin_placement -self > $STAGE_RPT/check_pin_placement.rpt

###############################################################################
# 3) Conexões lógicas de alimentação
###############################################################################
connect_pg_net -automatic
connect_pg_net -net $POWER_NET  [get_pins -physical_context */$POWER_NET]
connect_pg_net -net $GROUND_NET [get_pins -physical_context */$GROUND_NET]

# Saídas constantes: instr_addr_o[1:0] valem sempre 0 (endereço alinhado em
# 4 bytes). A síntese não pôs tie cell nelas e o connect_pg_net -automatic as
# liga direto em VSS, deixando pinos de sinal na rede de terra (terminais
# flutuantes no check_pg_connectivity). Uma saída não deve ser ligada direto
# em VDD/VSS (LVS/ESD), então cada uma passa a ser gerada por uma tie cell.
set tie_idx 0
foreach {pg_net tie_cell} [list $GROUND_NET $TIE_LOW $POWER_NET $TIE_HIGH] {
    set n [get_nets $pg_net]
    foreach_in_collection p [remove_from_collection [get_ports -quiet -of_objects $n] \
                                                    [get_ports [list $POWER_NET $GROUND_NET]]] {
        set pname [get_object_name $p]
        disconnect_net -net $n $p
        set c  [create_cell tie_port_$tie_idx [index_collection [get_lib_cells */$tie_cell] 0]]
        set nn [create_net tie_port_net_$tie_idx]
        connect_net -net $nn [get_pins -of_objects $c -filter "direction==out"]
        connect_net -net $nn $p
        puts "INFO: porta $pname desligada de $pg_net e ligada a [get_object_name $c] ($tie_cell)."
        incr tie_idx
    }
}
connect_pg_net -automatic

###############################################################################
# 4) Posicionamento grosseiro (só para o floorplan e a malha de alimentação)
###############################################################################
create_placement -floorplan -timing_driven -effort high

###############################################################################
# 5) Rede de alimentação: anel M8/M9, malha M8/M9 e trilhos M1
###############################################################################
remove_pg_strategies -all
remove_pg_patterns   -all
remove_routes -ring -stripe -lib_cell_pin_connect

# Anel em volta do core (cabe no offset de 20 µm: 2 + 3 + 2 + 3 = 10 µm)
create_pg_ring_pattern ring_pattern \
    -horizontal_layer M9 -horizontal_width 3 -horizontal_spacing 2 \
    -vertical_layer   M8 -vertical_width   3 -vertical_spacing   2
set_pg_strategy core_ring -core \
    -pattern {{name: ring_pattern} {nets: {VDD VSS}} {offset: {2 2}}}

# Malha sobre o core: M8/M9 grossa e faixas finas em M2.
# - As faixas M2 ligam os trilhos M1 à malha; sem elas o compile_pg descarta
#   a maior parte das vias empilhadas M1->M8 e os trilhos ficam flutuantes.
# - M8/M9 com 2 um: a malha global domina o IR drop; com 1 um a estimativa
#   analítica dava ~8,6% (VDD+VSS, corner FF); com 2 um, ~5,6%.
# - M2 a cada 30 um (alinhado ao pitch da malha), começando a 15 um da borda.
create_pg_mesh_pattern mesh_pattern -layers { \
    {{vertical_layer: M8}   {width: 2.0} {spacing: 2.0} {pitch: 30}} \
    {{horizontal_layer: M9} {width: 2.0} {spacing: 2.0} {pitch: 30}} \
    {{vertical_layer: M2}   {width: 0.3} {spacing: 0.3} {pitch: 30} {offset: 15}} }
set_pg_strategy core_mesh -core \
    -pattern {{name: mesh_pattern} {nets: {VDD VSS}}} \
    -extension {{stop: outermost_ring}}

# Trilhos M1 das células
create_pg_std_cell_conn_pattern rail_pattern -layers {M1}
set_pg_strategy m1_rails -core \
    -pattern {{name: rail_pattern} {nets: {VDD VSS}}} \
    -extension {{stop: outermost_ring}}

set_app_options -name plan.pgroute.ignore_signal_route -value true
compile_pg -strategies {core_ring core_mesh m1_rails}

# Pinos físicos VDD/VSS do bloco: terminais sobre os 4 lados do anel
foreach n [list $POWER_NET $GROUND_NET] {
    create_terminal -of_objects [get_shapes -of_objects [get_nets $n] -filter "shape_use==ring"]
}
puts "INFO: terminais de alimentação: [sizeof_collection [get_terminals -of_objects [get_ports [list $POWER_NET $GROUND_NET]]]]"

# Bloqueio de placement de 0,5 um sob cada strap M2 (0,3 um + 0,1 um de cada lado).
# Sem ele, células com pino M1 ficam encostadas nas vias VIA1 dos straps e o
# check_pg_drc acusa erros de espaçamento em M1 (225 na primeira versão).
foreach_in_collection sh [get_shapes -quiet -filter "layer_name==M2 && (owner.net_type==power || owner.net_type==ground)"] {
    lassign [get_attribute $sh bbox] ll ur
    create_placement_blockage -type hard -boundary [list \
        [list [expr {[lindex $ll 0]-0.1}] [lindex $ll 1]] \
        [list [expr {[lindex $ur 0]+0.1}] [lindex $ur 1]]]
}
puts "INFO: [sizeof_collection [get_placement_blockages -quiet]] bloqueios sob os straps M2."

check_pg_connectivity -check_std_cell_pins none > $STAGE_RPT/check_pg_connectivity.rpt
check_pg_drc -ignore_std_cells                  > $STAGE_RPT/check_pg_drc.rpt
check_pg_missing_vias                           > $STAGE_RPT/check_pg_missing_vias.rpt

###############################################################################
# 6) Estimativa de congestionamento e relatórios
###############################################################################
legalize_placement
route_global -floorplan true -congestion_map_only true

report_utilization            > $STAGE_RPT/utilization.rpt
report_design -floorplan      > $STAGE_RPT/design_floorplan.rpt
report_qor -summary           > $STAGE_RPT/qor_summary.rpt
report_congestion             > $STAGE_RPT/congestion.rpt

write_def -include {rows_tracks vias blockages specialnets} -compress gzip \
          $OUT_DIR/${DESIGN}_floorplan.def

save_block
save_lib

echo "********************************************************************************"
puts "INFO: O FLOORPLAN de ${DESIGN} foi concluído."
echo "********************************************************************************"
