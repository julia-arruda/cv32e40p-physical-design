# PLACEMENT - CV32E40P
# NAYARA RAMOS E JÚLIA ARRUDA | NDM RVT
# Rodar em tool_data/fc/pnr/work, depois do floorplan.tcl:
#   fc_shell -f ../placement.tcl | tee fc_placement.log
# Adaptado de physical_design_juliaArruda/tool_data/icc2/placement.tcl

source /home/julia.arruda/Downloads/hands_on1/cv32e40p-master/tool_data/fc/sintese/tech_setup1.tcl

set PREV_STAGE   "floorplan"
set STAGE        "placement"
set STAGE_RPT    "$RPT_DIR/$STAGE"
file mkdir $STAGE_RPT

open_lib $DESIGN_LIBRARY
copy_block -from ${DESIGN}_${PREV_STAGE} -to ${DESIGN}_${STAGE} -force
current_block ${DESIGN}_${STAGE}
link_block

set_svf -append $OUT_DIR/${DESIGN}_pnr.svf

###############################################################################
# 1) Checagens antes do placement
###############################################################################
if {[catch {check_design -checks pre_placement_stage} msg]} { puts "AVISO: check_design: $msg" }
report_scenarios -nosplit > $STAGE_RPT/scenarios.rpt

###############################################################################
# 2) Configuração
###############################################################################
# Sem cadeia de scan (sem SCANDEF): deixa o placement continuar
set_app_options -name place.coarse.continue_on_missing_scandef -value true

# Camadas de roteamento usadas na estimativa (M1 a M9)
remove_ignored_layers -all
set_ignored_layers -min_routing_layer M1 -max_routing_layer M9

# Tie cells disponíveis para a otimização
set_lib_cell_purpose -include optimization [get_lib_cells */${TIE_HIGH}]
set_lib_cell_purpose -include optimization [get_lib_cells */${TIE_LOW}]
set_app_options -name opt.tie_cell.max_fanout -value 5

# Legalizer respeitando a alimentação pré-roteada (nomes conferidos no man do X-2025.06-SP3)
set_app_options -name place.legalize.enable_prerouted_net_check          -value true
set_app_options -name place.legalize.enable_advanced_prerouted_net_check -value true
set_app_options -name place.legalize.use_eol_spacing_for_access_check    -value true
# Os bloqueios sob os straps M2 (criados no floorplan) são mantidos.

###############################################################################
# 3) Placement com otimização de timing e congestionamento
###############################################################################
place_opt
legalize_placement -incremental

# ECO de capacitância máxima (mesmo procedimento da síntese, sintese1.tcl):
# troca o driver que viola pela menor versão mais forte da mesma célula.
proc eco_fix_max_cap {{max_iter 3}} {
    for {set it 1} {$it <= $max_iter} {incr it} {
        update_timing
        redirect -variable rep {
            report_constraint -max_capacitance -all_violators -nosplit -scenarios [all_scenarios]
        }
        set drv_pins [lsort -unique [regexp -all -inline -line {PIN : (\S+)} $rep]]
        set drv_pins [lsearch -all -inline -not $drv_pins "PIN : *"]
        if {[llength $drv_pins] == 0} {
            puts "ECO max_cap: nenhuma violação (iteração $it)."
            return
        }
        set n 0
        foreach p $drv_pins {
            set cell [get_cells -quiet -of_objects [get_pins -quiet $p]]
            if {[sizeof_collection $cell] == 0} { continue }
            set ref [get_attribute $cell ref_name]
            if {![regexp {X(\d+)_} $ref -> cur]} { continue }
            # menor drive maior que o atual entre as alternativas da mesma função
            set best ""; set best_x 0
            foreach_in_collection lc [get_alternative_lib_cells -quiet $cell] {
                set lname [get_object_name $lc]
                if {[regexp {X(\d+)_} [file tail $lname] -> x] && $x > $cur} {
                    if {$best eq "" || $x < $best_x} { set best $lname; set best_x $x }
                }
            }
            if {$best eq ""} {
                puts "ECO max_cap: [get_object_name $cell] ($ref) sem versão maior; ignorada."
                continue
            }
            size_cell $cell $best
            puts "ECO max_cap: [get_object_name $cell] $ref -> [file tail $best]"
            incr n
        }
        puts "ECO max_cap: iteração $it, $n célula(s) trocada(s)."
        if {$n == 0} { return }
    }
}
eco_fix_max_cap 3
legalize_placement -incremental

# Garante que as células novas também estão ligadas a VDD/VSS
connect_pg_net -automatic

###############################################################################
# 4) Relatórios
###############################################################################
check_legality -verbose                 > $STAGE_RPT/legality.rpt
report_placement -verbose high          > $STAGE_RPT/placement.rpt
report_utilization                      > $STAGE_RPT/utilization.rpt
report_congestion -rerun_global_router  > $STAGE_RPT/congestion.rpt
check_pg_connectivity                   > $STAGE_RPT/check_pg_connectivity.rpt
check_pg_drc                            > $STAGE_RPT/check_pg_drc.rpt

report_qor -summary                     > $STAGE_RPT/qor_summary.rpt
report_qor -scenarios [all_scenarios]   > $STAGE_RPT/qor.rpt
report_area                             > $STAGE_RPT/area.rpt
foreach c {ss tt ff} {
    report_timing -scenarios func_$c -delay_type max -max_paths 10 -nosplit > $STAGE_RPT/timing_setup_$c.rpt
    report_timing -scenarios func_$c -delay_type min -max_paths 10 -nosplit > $STAGE_RPT/timing_hold_$c.rpt
}
report_constraint -all_violators -nosplit -scenarios [all_scenarios] > $STAGE_RPT/violators.rpt
report_power -scenarios func_tt         > $STAGE_RPT/power_tt.rpt

write_verilog $OUT_DIR/${DESIGN}_placement.v
write_def -compress gzip $OUT_DIR/${DESIGN}_placement.def

save_block
save_lib

echo "********************************************************************************"
puts "INFO: O PLACEMENT de ${DESIGN} foi concluído."
echo "********************************************************************************"
