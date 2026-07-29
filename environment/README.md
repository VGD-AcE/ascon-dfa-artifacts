# Environment

The routed implementations use SKY130HD at TT, 25 °C, 1.8 V, and a 10-ns / 100-MHz clock target. OpenROAD/Yosys/Docker and host-tool records are retained in this directory.

Runtime power is estimated from zero-delay final-netlist VCD activity imported into the routed OpenROAD design with SPEF and the TT Liberty model. Default-activity power is retained as a diagnostic control.
