# FORMALITY: netlist da síntese (referência) x netlist do placement (implementação)
# NAYARA RAMOS E JÚLIA ARRUDA | RVT
# Verifica se o place_opt (buffers, troca de células, ECO de capacitância e
# tie cells nas saídas constantes) não mudou a função lógica.
# Rodar em tool_data/fm/work:  fm_shell -f ../fm_synth_vs_placement.tcl | tee fm_placement.log

set PRJT_BASE  "/home/julia.arruda/Downloads/hands_on1/cv32e40p-master"
set TOP        "cv32e40p_top"
set REF_NET    "$PRJT_BASE/outputs/fc/cv32e40p_syn.v"
set IMP_NET    "$PRJT_BASE/outputs/fc/cv32e40p_placement.v"
set SVF        "$PRJT_BASE/outputs/fc/cv32e40p_pnr.svf"
set LIB_DB     "$PRJT_BASE/ref/DBs/saed32rvt_ss0p95v125c.db"
set RPT        "$PRJT_BASE/rpt/fm_placement"
file mkdir $RPT

foreach f [list $REF_NET $IMP_NET $LIB_DB] {
    if {![file exists $f]} { error "ERRO: arquivo não encontrado: $f" }
}

# Guia do P&R (se existir)
if {[file exists $SVF]} { set_svf $SVF }

read_db -technology_library $LIB_DB

# ---------------- REFERÊNCIA: netlist da síntese ----------------
read_verilog -r -libname WORK $REF_NET
set_top r:/WORK/$TOP

# ---------------- IMPLEMENTAÇÃO: netlist do placement ----------------
read_verilog -i -libname WORK $IMP_NET
set_top i:/WORK/$TOP

# ---------------- Comparação ----------------
match
report_unmatched_points > $RPT/unmatched.rpt

set ok [verify]

report_status             > $RPT/status.rpt
report_failing_points     > $RPT/failing.rpt
report_aborted_points     > $RPT/aborted.rpt
analyze_points -failing   > $RPT/analyze_failing.rpt

if {$ok} {
    puts "INFO: FORMALITY PASSOU: netlist da síntese e do placement são equivalentes."
} else {
    puts "INFO: FORMALITY FALHOU: ver $RPT/failing.rpt e $RPT/unmatched.rpt"
}
exit
