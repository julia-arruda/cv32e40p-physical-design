# NDM RVT com 3 PVTs (ss0p95v125c, tt1p05v25c, ff1p16vn40c) - SAED32
# NAYARA RAMOS E JÚLIA ARRUDA | baseado no ndm_std.tcl (lab3)
# Rodar em tool_data/lm/work:  lm_shell -f ../ndm_rvt_3pvt.tcl

set PRJT_BASE "/home/julia.arruda/Downloads/hands_on1/cv32e40p-master"
set tech_file "$PRJT_BASE/ref/tech/saed32nm_1p9m.tf"
set lef_file  "$PRJT_BASE/lef/saed32nm_rvt_1p9m.lef"
set db_dir    "$PRJT_BASE/ref/DBs"
set out_ndm   "$PRJT_BASE/ref/CLIBs/saed32rvt_c_3pvt.ndm"

set db_files [list \
    $db_dir/saed32rvt_ss0p95v125c.db \
    $db_dir/saed32rvt_tt1p05v25c.db \
    $db_dir/saed32rvt_ff1p16vn40c.db ]

foreach f [concat [list $tech_file $lef_file] $db_files] {
    if {![file exists $f]} { error "ERRO: arquivo não encontrado: $f" }
}
if {[file exists $out_ndm]} { error "ERRO: $out_ndm já existe; apague ou renomeie antes." }

set_app_options -as_user_default -name lib.workspace.group_libs_naming_strategies -value "common_prefix common_suffix common_prefix_and_common_suffix first_logical_lib_name"
set_app_options -as_user_default -name lib.workspace.group_libs_create_slg -value false
set_app_options -as_user_default -name lib.workspace.allow_missing_related_pg_pins -value true
set_app_options -as_user_default -name lib.workspace.remove_frame_bus_properties -value true
set_app_options -as_user_default -name lib.workspace.save_design_views -value true
set_app_options -as_user_default -name link.require_physical -value true
set_app_options -as_user_default -name design.bus_delimiters -value {[]}
set_app_options -as_user_default -name lib.logic_model.require_same_opt_attrs -value false
set_app_options -as_user_default -name lib.logic_model.use_db_rail_names -value true
set_app_options -as_user_default -name lib.logic_model.auto_remove_timing_only_designs -value true
set_app_options -as_user_default -name lib.physical_model.connect_within_pin -value true
set_app_options -as_user_default -name lib.physical_model.hierarchical -value true
set_app_options -as_user_default -name lib.physical_model.merge_metal_blockage -value false
set_app_options -as_user_default -name lib.physical_model.block_all -value auto
set_app_options -as_user_default -name lib.physical_model.preserve_metal_blockage -value auto

create_workspace saed32rvt_c_3pvt -tech $tech_file -flow normal

read_lef $lef_file

# Label de processo = 2º campo do nome (ex.: ss0p95v125c)
foreach db $db_files {
    set label [regsub {\.db$} [lindex [split [file tail $db] "_"] 1] ""]
    puts "INFO: read_db $db  (process_label $label)"
    read_db $db -process_label $label
}

set_attribute [get_site_defs unit] is_default true
set_attribute [get_site_defs unit] symmetry Y
set_attribute [get_layers {M3 M5 M7 M9}]    routing_direction vertical
set_attribute [get_layers {M1 M2 M4 M6 M8}] routing_direction horizontal

check_workspace -allow_missing
commit_workspace -output $out_ndm
remove_workspace

puts "INFO: NDM gerado em $out_ndm"
exit
