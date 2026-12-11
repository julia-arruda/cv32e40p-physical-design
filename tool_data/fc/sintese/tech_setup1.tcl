
# NAYARA RAMOS E JULIA ARRUDA | NDM RVT
# Carregado por init_design.tcl. Não rodar sozinho.

## Caminhos
set PRJT_BASE       "/home/julia.arruda/Downloads/hands_on1/cv32e40p-master"
set DESIGN          "cv32e40p"
set TOP_MODULE      "cv32e40p_top"
set DESIGN_LIBRARY  "${DESIGN}.dlib"
set RTL_DIR         "$PRJT_BASE/rtl"
set FLIST           "$RTL_DIR/flist.f"
set TECH_DIR        "$PRJT_BASE/ref/tech"
set NDM_DIR         "$PRJT_BASE/ref/CLIBs"
set OUT_DIR         "$PRJT_BASE/outputs/fc"
set RPT_DIR         "$PRJT_BASE/rpt"
set SDC             "$PRJT_BASE/constraints/cv32e40p_core.sdc"

## Tecnologia e referências
set TECH_FILE          "$TECH_DIR/saed32nm_1p9m.tf"
set REFERENCE_LIBRARY  [list $NDM_DIR/rvt_physical_only.ndm $NDM_DIR/saed32rvt_c_3pvt.ndm]

## Parasitas (TLU+)
set TLUPLUS_TYP_FILE   "$TECH_DIR/saed32nm_1p9m_nominal.tluplus"
set TLUPLUS_MAX_FILE   "$TECH_DIR/saed32nm_1p9m_Cmax.tluplus"
set TLUPLUS_MIN_FILE   "$TECH_DIR/saed32nm_1p9m_Cmin.tluplus"
set TLUPLUS_MAP_FILE   "$TECH_DIR/saed32nm_tf_itf_tluplus.map"

## Alimentação
set POWER_NET   VDD
set GROUND_NET  VSS

## Células
set TIE_HIGH    "TIEH_RVT"
set TIE_LOW     "TIEL_RVT"
set CLOCK_GATE  "CGLPPRX2_RVT"
