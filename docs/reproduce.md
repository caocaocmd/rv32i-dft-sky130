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

The script defaults to `MAX_ROUNDS=5` and `THRESHOLD=95.0`. The checked-in SA reports for `rv32i_csr` and `rv32i_trap_ctrl` already record `atpg_rounds=20` and `MAX_ROUNDS` termination, with 15 remaining `never_attempted` faults. Setting `MAX_ROUNDS=20 THRESHOLD=100.0` alone is therefore not evidence that these faults will close. Further ATPG experiments need new reports and recorded settings; `THRESHOLD` is a reporting target, not a coverage guarantee.

## 3. SCANCTRL11 & SoC Firmware

    cd verif/scanctrl11_sram_tap_e2e && JOBS=2 bash run.sh

SoC top modules default `ROM_HEX` to `firmware/stage5_o2_firmware.hex`.

## 4. Regenerate Documentation Data

From the repository root, using Python 3 (standard library only):

    python scripts/docs/generate_results.py

This reads all 36 checked-in block reports and regenerates `docs/results.md`, `docs/coverage_data.csv`, and the two SVG charts under `docs/assets/`. It does not run ATPG or modify the original reports. See [data definitions and source links](results.md).
