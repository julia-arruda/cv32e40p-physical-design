# SCENARIOS: modos, corners, cenários, parasitas, PVT, derates e SDC


remove_scenarios -all
remove_corners -all
remove_modes -all

# Modelos de fio (TLU+): Cmax = pior setup, nominal = típico, Cmin = pior hold
read_parasitic_tech -tlup $TLUPLUS_MAX_FILE -layermap $TLUPLUS_MAP_FILE -name Cmax
read_parasitic_tech -tlup $TLUPLUS_TYP_FILE -layermap $TLUPLUS_MAP_FILE -name nominal
read_parasitic_tech -tlup $TLUPLUS_MIN_FILE -layermap $TLUPLUS_MAP_FILE -name Cmin


create_mode func
foreach c {ss tt ff} {
    create_corner $c
    create_scenario -name func_$c -mode func -corner $c
}

# Condição de cada corner: {fator de processo, tensão VDD (V), temperatura (°C), label do NDM}
# ss: timing de setup | tt: potência | ff: timing de hold
array set PVT {
    ss {0.99 0.95 125 ss0p95v125c}
    tt {1.00 1.05 25  tt1p05v25c}
    ff {1.01 1.16 -40 ff1p16vn40c}
}


array set TLU {ss Cmax tt nominal ff Cmin}

foreach c {ss tt ff} {
    current_corner $c
    lassign $PVT($c) p v t lbl
    set_process_number $p
    set_process_label  $lbl
    set_voltage $v  -object_list [get_supply_nets $POWER_NET]
    set_voltage 0   -object_list [get_supply_nets $GROUND_NET]
    set_temperature $t
    set_parasitic_parameters -corner $c -early_spec $TLU($c) -late_spec $TLU($c)
    set_timing_derate -late  1.05
    set_timing_derate -early 0.95
}

report_pvt


foreach s {func_ss func_tt func_ff} {
    current_scenario $s
    source $SDC
}

report_clocks



set_scenario_status func_ss -active true -setup true  -hold false -leakage_power false -dynamic_power false
set_scenario_status func_ff -active true -setup false -hold true  -leakage_power false -dynamic_power false
set_scenario_status func_tt -active true -setup true  -hold true  -leakage_power true  -dynamic_power true
report_scenarios

check_timing
