export PLATFORM = sky130hd
export DESIGN_NAME = ascon128a_islock_post_offline_f4
export DESIGN_NICKNAME = ascon_islock_post_offline_f4_min

# Exactly one synthesizable RTL file.
export VERILOG_FILES = $(DESIGN_HOME)/src/$(DESIGN_NICKNAME)/ascon128a_islock_post_offline_f4_min.sv
export SDC_FILE = $(DESIGN_HOME)/$(PLATFORM)/$(DESIGN_NICKNAME)/constraint.sdc

# Same comparison settings used for Baseline and Snapshot.
export ABC_AREA = 1
export CORE_UTILIZATION = 35
export CORE_ASPECT_RATIO = 1
export CORE_MARGIN = 10
export PLACE_DENSITY = 0.55
export TNS_END_PERCENT = 100
export DETAILED_METRICS = 1
