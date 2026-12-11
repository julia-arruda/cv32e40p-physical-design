# SÍNTESE LÓGICA - CV32E40P
# NAYARA RAMOS E JÚLIA ARRUDA | NDM RVT


open_lib $DESIGN_LIBRARY
open_block ${DESIGN}_init


set_svf -append $OUT_DIR/${DESIGN}.svf


set_lib_cell_purpose -include optimization [get_lib_cells */${TIE_HIGH}]
set_lib_cell_purpose -include optimization [get_lib_cells */${TIE_LOW}]


set_clock_gating_objects -exclude [get_cells core_i]
report_clock_gating_objects > $RPT_DIR/clock_gating_objects.rpt

# Mapeamento inicial do RTL para células
compile_fusion -to initial_map
report_area > $RPT_DIR/area_map.rpt
report_timing -scenarios [all_scenarios] -report_by scenario > $RPT_DIR/timing_map.rpt


compile_fusion -from logic_opto

# Tie cells após a otimização
add_tie_cells -tie_high_lib_cells [get_lib_cells */${TIE_HIGH}] \
              -tie_low_lib_cells  [get_lib_cells */${TIE_LOW}]
puts "Tie cells: TIEL=[sizeof_collection [get_cells -hierarchical -quiet -filter "ref_name==${TIE_LOW}"]] TIEH=[sizeof_collection [get_cells -hierarchical -quiet -filter "ref_name==${TIE_HIGH}"]]"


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

# Relatórios de QoR, área e timing
report_qor > $RPT_DIR/qor.rpt
report_qor -scenarios [all_scenarios] > $RPT_DIR/qor_scenarios.rpt
report_area > $RPT_DIR/area.rpt

# Setup e hold de cada corner, 10 piores caminhos
foreach c {ss tt ff} {
    report_timing -scenarios func_$c -delay_type max -max_paths 10 -nosplit > $RPT_DIR/03_timing_setup_$c.rpt
    report_timing -scenarios func_$c -delay_type min -max_paths 10 -nosplit > $RPT_DIR/03_timing_hold_$c.rpt
}

# Violações elétricas (transição e capacitância máximas)
report_constraint -all_violators -max_transition -max_capacitance -nosplit \
    -scenarios [all_scenarios] > $RPT_DIR/03_violacoes_eletricas.rpt
report_constraint -all_violators -scenarios [all_scenarios] > $RPT_DIR/03_violators.rpt

# Caminhos in-to-out
report_timing -from [all_inputs] -to [all_outputs] -scenarios [all_scenarios] \
    -report_by scenario -max_paths 10 -nosplit > $RPT_DIR/03_timing_in2out.rpt

# Potência: liga leakage e dynamic só em ss e ff, e desliga depois
foreach s {func_ss func_ff} { set_scenario_status $s -leakage_power true -dynamic_power true }
foreach c {ss tt ff} { report_power -scenarios func_$c -hierarchy > $RPT_DIR/03_power_$c.rpt }
foreach s {func_ss func_ff} { set_scenario_status $s -leakage_power false -dynamic_power false }

# Clock gating (só os do RTL)
report_clock_gating > $RPT_DIR/03_clock_gating.rpt

# Checagem final antes de exportar para o Formality
if {[catch {check_design -checks pre_placement_stage} msg]} { puts "AVISO: check_design: $msg" }

# Salvar a síntese e exportar a netlist
save_block -as ${DESIGN}_synth
save_lib
write_verilog $OUT_DIR/${DESIGN}_syn.v
write_sdc -output $OUT_DIR/${DESIGN}_syn.sdc

echo "********************************************************************************"
puts "INFO: A SÍNTESE de ${DESIGN} foi concluída (SYNTHESIS COMPLETED)."
echo "********************************************************************************"
