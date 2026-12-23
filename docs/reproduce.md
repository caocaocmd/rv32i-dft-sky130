# Reproduction Guide

## 1. Prerequisites
- OSS CAD Suite (`yosys` 0.70+) and `faultflow` with `sky130_fd_sc_hd`
- Verilator, `make`, and `g++` (for `verif/scanctrl11_sram_tap_e2e`)

    export FAULTFLOW_HOME=/path/to/faultflow
    export SIM_THREADS=2

## 2. Per-Block Sky130 ATPG (run from repo root)

    ./scripts/atpg/run_block_atpg.sh rv32i_lsu        rtl/soc/core/rv32i_lsu.v         4 "sa loc los"
    ./scripts/atpg/run_block_atpg.sh rv32i_trap_ctrl  rtl/soc/core/rv32i_trap_ctrl.v   4 "sa loc los"
    ./scripts/atpg/run_block_atpg.sh rv32i_uart       rtl/soc/periph/rv32i_uart.v      4 "sa loc los"
    ./scripts/atpg/run_block_atpg.sh rv32i_fetch_bpu  rtl/soc/bpu/rv32i_fetch_bpu.v    8 "sa loc los"
    ./scripts/atpg/run_block_atpg.sh rv32i_csr        rtl/soc/core/rv32i_csr.v         8 "sa loc los"
    ./scripts/atpg/run_block_atpg.sh jtag_tap_fsm     rtl/dft/jtag_tap_fsm.v           1 "sa loc los"
    ./scripts/atpg/run_block_atpg.sh scanctrl_cdc     rtl/dft/scanctrl_cdc.v           2 "sa loc los"
    ./scripts/atpg/run_block_atpg.sh bisr2_core       atpg/bundles/bisr2_core_bundle.v 8 "sa"
    ./scripts/atpg/run_block_atpg.sh bira             rtl/dft_bisr/bira.v              4 "loc los"
    ./scripts/atpg/run_block_atpg.sh fail_table       rtl/dft_bisr/fail_table.v        4 "loc los"
    ./scripts/atpg/run_block_atpg.sh bisr_word_router rtl/dft_bisr/bisr_word_router.v  4 "loc los"
    ./scripts/atpg/run_block_atpg.sh pmbist_collect   rtl/dft_bisr/pmbist_collect.v    4 "loc los"

Combinational blocks (Stuck-at):

    for m in alu decoder branch_unit imm_gen forward_unit hazard_unit; do
      ./scripts/atpg/run_block_atpg.sh "$m" "rtl/soc/core/${m}.v" 0 "comb"
    done

To close the 15 `never_attempted` SA faults (`rv32i_csr`, `rv32i_trap_ctrl`), pass `MAX_ROUNDS=20 THRESHOLD=100.0`.

## 3. SCANCTRL11 & SoC Firmware

    cd verif/scanctrl11_sram_tap_e2e && JOBS=2 bash run.sh

SoC top modules default `ROM_HEX` to `firmware/stage5_o2_firmware.hex`.
