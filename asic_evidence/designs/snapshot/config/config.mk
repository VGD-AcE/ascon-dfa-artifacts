export PLATFORM = sky130hd
export DESIGN_NAME = ascon128a_snapshot_area_min_tag_fpga_opt
export DESIGN_NICKNAME = ascon_snapshot
export VERILOG_FILES = $(sort $(wildcard $(DESIGN_HOME)/src/$(DESIGN_NICKNAME)/*.v))
export SDC_FILE = $(DESIGN_HOME)/$(PLATFORM)/$(DESIGN_NICKNAME)/constraint.sdc

# Common comparison settings
export ABC_AREA = 1
export CORE_UTILIZATION = 35
export CORE_ASPECT_RATIO = 1
export CORE_MARGIN = 10
export PLACE_DENSITY = 0.55
export TNS_END_PERCENT = 100
export DETAILED_METRICS = 1
