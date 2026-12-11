# CHECAGENS DE FLOORPLAN E PLACEMENT - CV32E40P
# NAYARA RAMOS E JÚLIA ARRUDA | NDM RVT
# Só leitura: não salva nada na dlib.
# Rodar em tool_data/fc/pnr/work:  fc_shell -f ../checagens.tcl | tee fc_checagens.log
# Relatórios em rpt/checagens_fp_place/ (resumo em RESUMO.md)
source /home/julia.arruda/Downloads/hands_on1/cv32e40p-master/tool_data/fc/sintese/tech_setup1.tcl
set D $RPT_DIR/checagens_fp_place
file mkdir $D
open_lib $DESIGN_LIBRARY
proc run {f cmd} {
    global D
    puts "=== CHECK $f"
    if {[catch {redirect -file $D/$f.rpt $cmd} msg]} { puts "CHECKERR $f: $msg" }
}
############## FLOORPLAN ##############
open_block cv32e40p_floorplan
link_block
run fp_01_check_design_floorplan   {check_design -checks {dp_pre_floorplan dp_floorplan_rules physical_constraints pin_placement}}
run fp_02_check_pin_placement      {check_pin_placement -self -pin_spacing true -layers true -shorts true -pin_mask_constraint true}
run fp_03_report_design_floorplan  {report_design -floorplan}
run fp_04_report_utilization       {report_utilization}
run fp_05_check_pg_connectivity    {check_pg_connectivity}
run fp_06_check_pg_drc             {check_pg_drc}
run fp_07_check_pg_missing_vias    {check_pg_missing_vias}
run fp_08_report_pins_por_lado     {
    lassign [lindex [get_attribute [current_block] boundary_bbox] 1] xmax ymax
    array set s {L 0 R 0 B 0 T 0}
    foreach_in_collection t [get_terminals -quiet -filter "port.port_type==signal"] {
        lassign [lindex [get_attribute $t bbox] 0] x y
        if {$x < 1} {incr s(L)} elseif {$x > $xmax-1} {incr s(R)} elseif {$y < 1} {incr s(B)} else {incr s(T)}
    }
    puts "Pinos de sinal por lado: esquerda=$s(L) direita=$s(R) baixo=$s(B) cima=$s(T)"
    puts "Portas sem terminal: [get_object_name [get_ports -quiet -filter {port_type==signal && physical_status==unplaced}]]"
}
close_blocks -force cv32e40p_floorplan
############## PLACEMENT ##############
open_block cv32e40p_placement
link_block
run pl_01_check_legality           {check_legality -verbose}
run pl_02_check_design_placement   {check_design -checks {pre_clock_tree_stage legality netlist physical_constraints design_mismatch timing scan_chain clock_trees}}
run pl_03_check_netlist            {check_netlist -summary}
run pl_04_check_timing             {check_timing}
run pl_05_report_qor               {report_qor -scenarios [all_scenarios] -significant_digits 3}
run pl_06_setup_todos_cenarios     {report_timing -delay_type max -scenarios [all_scenarios] -report_by scenario -max_paths 5 -nosplit -significant_digits 3}
run pl_07_hold_todos_cenarios      {report_timing -delay_type min -scenarios [all_scenarios] -report_by scenario -max_paths 5 -nosplit -significant_digits 3}
run pl_08_violacoes_eletricas      {report_constraint -all_violators -max_transition -max_capacitance -nosplit -scenarios [all_scenarios]}
run pl_09_todas_violacoes          {report_constraint -all_violators -nosplit -scenarios [all_scenarios]}
run pl_10_check_routability        {check_routability}
run pl_11_congestion               {report_congestion -rerun_global_router}
run pl_12_net_fanout               {report_net_fanout -high_fanout}
run pl_13_ideal_network            {report_ideal_network -scenarios [all_scenarios]}
run pl_14_clock_gating             {report_clock_gating}
run pl_15_check_pg_connectivity    {check_pg_connectivity}
run pl_16_check_pg_drc             {check_pg_drc}
run pl_17_check_pg_missing_vias    {check_pg_missing_vias}
run pl_18_check_lvs_pg             {check_lvs -nets {VDD VSS} -checks {short open floating_routes} -max_errors 1000}
run pl_19_report_placement         {report_placement -verbose high}
run pl_20_tie_cells                {
    foreach_in_collection c [get_cells -hierarchical -quiet -filter "ref_name==TIEL_RVT || ref_name==TIEH_RVT"] {
        puts "[get_object_name $c] [get_attribute $c ref_name] origin=[get_attribute $c origin] -> [get_object_name [get_nets -of_objects [get_pins -of_objects $c -filter direction==out]]]"
    }
    puts "portas de sinal em rede PG: [get_object_name [remove_from_collection [get_ports -quiet -of_objects [get_nets {VDD VSS}]] [get_ports {VDD VSS}]]]"
}
run pl_21_cells_fora_core          {
    set core [get_attribute [current_block] core_area_boundary]
    puts "core: $core"
    puts "células não posicionadas: [sizeof_collection [get_cells -hierarchical -quiet -filter {is_hierarchical==false && physical_status==unplaced}]]"
}
run pl_23_check_netlist_portas      {check_netlist -ports}
run pl_24_check_netlist_cells       {check_netlist -cells}
run pl_25_check_netlist_nets        {check_netlist -nets}
run pl_22_power                    {report_power -scenarios [all_scenarios]}
close_blocks -force
puts "=== FIM"
