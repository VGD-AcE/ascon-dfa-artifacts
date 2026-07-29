export PLATFORM = sky130hd
export DESIGN_NAME = ascon128a_islock_post_online_f8
export DESIGN_NICKNAME = ascon_islock_post_online_f8

export VERILOG_FILES = \
  $(DESIGN_HOME)/src/$(DESIGN_NICKNAME)/00_ascon_islock_post_online_f8_common.sv \
  $(DESIGN_HOME)/src/$(DESIGN_NICKNAME)/10_ascon128a_islock_post_online_f8.sv

export SDC_FILE = $(DESIGN_HOME)/$(PLATFORM)/$(DESIGN_NICKNAME)/constraint.sdc

# Same physical-design settings used for Baseline, Snapshot and offline Folded-4.
export ABC_AREA = 1
export CORE_UTILIZATION = 35
export CORE_ASPECT_RATIO = 1
export CORE_MARGIN = 10
export PLACE_DENSITY = 0.55
export TNS_END_PERCENT = 100
export DETAILED_METRICS = 1
