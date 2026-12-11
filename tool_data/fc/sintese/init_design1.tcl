# INIT DESIGN: rodar ANTES DA SÍNTESE LÓGICA 
# NAYARA RAMOS E JÚLIA ARRUDA | NDM RVT


set SCRIPT_DIR "/home/julia.arruda/Downloads/hands_on1/cv32e40p-master/tool_data/fc/sintese"
source $SCRIPT_DIR/tech_setup1.tcl

# 1) Checar entradas antes de qualquer comando da ferramenta
foreach f [list $SDC $FLIST $TECH_FILE $TLUPLUS_MAX_FILE $TLUPLUS_TYP_FILE \
                $TLUPLUS_MIN_FILE $TLUPLUS_MAP_FILE] {
    if {![file exists $f]} { error "ERRO: arquivo não encontrado: $f" }
}
foreach ref $REFERENCE_LIBRARY {
    if {![file exists $ref]} { error "ERRO: biblioteca de referência não encontrada: $ref" }
}

# Diretórios de saída
file mkdir $OUT_DIR
file mkdir $RPT_DIR

set_svf $OUT_DIR/${DESIGN}.svf

# Biblioteca do projeto
file delete -force $DESIGN_LIBRARY
create_lib -technology $TECH_FILE -ref_libs $REFERENCE_LIBRARY $DESIGN_LIBRARY

# Caminhos de include do RTL
set RTL_INCLUDES [list \
    $RTL_DIR/include \
    $RTL_DIR/vendor/pulp_platform_common_cells/include \
    $RTL_DIR/vendor/pulp_platform_fpnew/src ]
foreach d $RTL_INCLUDES {
    if {[file isdirectory $d]} {
        lappend search_path $d
    } else {
        puts "AVISO: diretório de include não encontrado: $d"
    }
}


set RTL_FILES {}
set fl [open $FLIST r]
while {[gets $fl line] >= 0} {
    set line [string trim $line]
    if {$line eq "" || [string index $line 0] eq "#"} { continue }
    if {[string match "+incdir+*" $line]} {
        foreach d [split [string range $line 8 end] "+"] {
            if {$d ne ""} { lappend search_path $d }
        }
        continue
    }
    if {[string index $line 0] eq "-"} {
        puts "AVISO: opção do flist.f não tratada pelo script: $line"
        continue
    }
    # Caminhos relativos no flist.f são relativos a $RTL_DIR (projeto autocontido)
    if {[file pathtype $line] eq "relative"} { set line [file join $RTL_DIR $line] }
    lappend RTL_FILES $line
}
close $fl

if {[llength $RTL_FILES] == 0} { error "ERRO: nenhum arquivo RTL lido de $FLIST" }

analyze -format sverilog $RTL_FILES
elaborate $TOP_MODULE


set_top_module $TOP_MODULE


# Modos, corners, cenários, parasitas, PVT e SDC
source $SCRIPT_DIR/scenarios1.tcl

# Checagens antes de salvar
if {[catch {check_design -checks dp_pre_floorplan} msg]} { puts "AVISO: check_design: $msg" }
check_timing

# Reports dos cenários 
redirect -file $RPT_DIR/${DESIGN}_scenarios.rpt { report_scenarios }
redirect -file $RPT_DIR/${DESIGN}_qor.rpt { report_qor }
redirect -file $RPT_DIR/${DESIGN}_area.rpt { report_area }
redirect -file $RPT_DIR/${DESIGN}_constraint.rpt { report_constraint -all_violators }

foreach_in_collection s [all_scenarios] {
    set sname [get_object_name $s]
    current_scenario $s
    redirect -file $RPT_DIR/${DESIGN}_${sname}_setup.rpt { report_timing -delay_type max -max_paths 10 }
    redirect -file $RPT_DIR/${DESIGN}_${sname}_hold.rpt { report_timing -delay_type min -max_paths 10 }
}


save_block -as ${DESIGN}_init
save_lib

echo "********************************************************************************"
puts "INFO: O INIT DESIGN para ${DESIGN} foi concluído."
echo "********************************************************************************"
