# DFT & Verification Architecture

## 1. Subsystems
- **RV32I Core** (`rtl/soc/core/`, `rtl/soc/bpu/`, `rtl/soc/periph/`): `rv32i_core_bayes` with LSU, CSR, trap controller, fetch/BPU interface, UART, and 6 combinational units (`alu`, `decoder`, `branch_unit`, `imm_gen`, `forward_unit`, `hazard_unit`).
- **Memory DFT** (`rtl/dft_bisr/`): MBIST (`pmbist2`, `pmbist_collect`), fail-address capture (`fail_table`), BIRA (`bira`), and word-level BISR (`bisr_word_router`, `bisr2_core`) targeting Sky130 `sram22_1024x32m8w8`.
- **Test Access & Scan** (`rtl/dft/`): IEEE 1149.1 JTAG TAP (`jtag_tap_fsm`), CDC (`scanctrl_cdc`), iJTAG wrapper, and SCANCTRL11 end-to-end verification (`verif/scanctrl11_sram_tap_e2e/`).

## 2. Hierarchical ATPG Partitioning
Full-core Sky130 scan insertion (`rv32i_core_bayes`, 8 chains, 4,393 FFs, 21,850 cells) passes `scan --techmap` and `scan-check (techmap_equiv=PASS)`. Because flat simulation of 164,530 uncollapsed faults exceeds 7.7 GiB RAM, ATPG runs hierarchically across 14 blocks under 410 MB peak RSS.
