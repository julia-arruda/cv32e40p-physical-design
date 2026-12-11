# FORMALITY: Teste formal de equivalência matemática e a lógica do design. 
# NAYARA RAMOS E JÚLIA ARRUDA |  RVT
# Rodar em tool_data/fm/work:  fm_shell -f ../fm_cv32e40p.tcl | tee fm.log

set PRJT_BASE  "/home/julia.arruda/Downloads/hands_on1/cv32e40p-master"
set TOP        "cv32e40p_top"
set RTL_DIR    "$PRJT_BASE/rtl"
set FLIST      "$RTL_DIR/flist.f"
set SVF        "$PRJT_BASE/outputs/fc/cv32e40p.svf"
set NETLIST    "$PRJT_BASE/outputs/fc/cv32e40p_syn.v"
set LIB_DB     "$PRJT_BASE/ref/DBs/saed32rvt_ss0p95v125c.db"
set RPT        "$PRJT_BASE/rpt/fm"
file mkdir $RPT

foreach f [list $FLIST $SVF $NETLIST $LIB_DB] {
    if {![file exists $f]} { error "ERRO: arquivo não encontrado: $f" }
}

# Guia da síntese (renomeações, retiming, constantes...)
set_svf $SVF

# Biblioteca de células (mesmas células da netlist)
read_db -technology_library $LIB_DB


set_app_var hdlin_error_on_mismatch_message false

# Mesmos includes usados no init_design1.tcl
foreach d [list $RTL_DIR/include \
                $RTL_DIR/vendor/pulp_platform_common_cells/include \
                $RTL_DIR/vendor/pulp_platform_fpnew/src] {
    if {[file isdirectory $d]} { lappend search_path $d }
}
# Mesma leitura do flist.f do init_design1.tcl
set RTL_FILES {}
set fl [open $FLIST r]
while {[gets $fl line] >= 0} {
    set line [string trim $line]
    if {$line eq "" || [string index $line 0] eq "#"} { continue }
    if {[string match "+incdir+*" $line]} {
        foreach d [split [string range $line 8 end] "+"] { if {$d ne ""} { lappend search_path $d } }
        continue
    }
    if {[string index $line 0] eq "-"} { continue }
    # Caminhos relativos no flist.f são relativos a $RTL_DIR (projeto autocontido)
    if {[file pathtype $line] eq "relative"} { set line [file join $RTL_DIR $line] }
    lappend RTL_FILES $line
}
close $fl
read_sverilog -r -libname WORK $RTL_FILES
set_top r:/WORK/$TOP

# ---------------- IMPLEMENTAÇÃO: netlist ----------------
read_verilog -i -libname WORK $NETLIST
set_top i:/WORK/$TOP

# ---------------- Comparação ----------------
match
report_unmatched_points > $RPT/unmatched.rpt

set ok [verify]

report_status             > $RPT/status.rpt
report_failing_points     > $RPT/failing.rpt
report_aborted_points     > $RPT/aborted.rpt
report_guidance -summary  > $RPT/svf_summary.rpt
analyze_points -failing   > $RPT/analyze_failing.rpt

if {$ok} {
    puts "INFO: FORMALITY PASSOU: RTL e netlist são equivalentes."
} else {
    puts "INFO: FORMALITY FALHOU: ver $RPT/failing.rpt e $RPT/unmatched.rpt"
}
exit
