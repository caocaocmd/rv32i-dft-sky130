# RV32I SoC DFT & Hierarchical ATPG on Sky130

Open-source DFT flow for `rv32i_core_bayes` and Sky130 SRAM BISR/MBIST using Yosys, Verilator, and faultflow.

## Key Results
- **Stuck-at (14 blocks: 8 scan + 6 comb)**: 99.076% FC / 99.959% TC (36,979 / 36,994; 2,219 compacted vectors)
- **Transition LOC (11 scan blocks)**: 43.991% FC / 95.033% TC (1,927 compacted vectors)
- **Transition LOS (11 scan blocks)**: 70.873% FC / 100.000% TC (+26.883% FC over LOC; 2,267 compacted vectors)
- **Scope**: 100% TC applies per block under each fault model and exclusion policy, not flat full-chip 100% FC.
- **Patterns**: `--export-patterns` writes pre-compaction `raw_vectors`, while `.rpt` reports compacted `vector_count`. Full patterns are available in [rv32i-dft-sky130-patterns.zip](atpg/patterns/rv32i-dft-sky130-patterns.zip).

## Documentation
- [Architecture](docs/architecture.md) | [Reproduce](docs/reproduce.md) | [Limitations](docs/limitations.md) | [LICENSE](LICENSE)

# Sky130 Hierarchical ATPG Final Report (Stuck-at / LOC / LOS)

## 1. Stuck-at Coverage (14 blocks)
| Block | Type | Raw | Denom | Det | Red | UD | FC% | TC% | Vec |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| `bisr2_core` | scan | 22020 | 11614 | 11614 | 177 | 0 | 98.499% | 100.000% | 675 |
| `jtag_tap_fsm` | scan | 336 | 226 | 226 | 5 | 0 | 97.835% | 100.000% | 16 |
| `rv32i_csr` | scan | 12936 | 7783 | 7770 | 50 | 13 | 99.196% | 99.833% | 381 |
| `rv32i_fetch_bpu` | scan | 6010 | 3665 | 3665 | 33 | 0 | 99.108% | 100.000% | 175 |
| `rv32i_lsu` | scan | 5234 | 3071 | 3071 | 9 | 0 | 99.708% | 100.000% | 281 |
| `rv32i_trap_ctrl` | scan | 3020 | 2157 | 2155 | 1 | 2 | 99.861% | 99.907% | 100 |
| `rv32i_uart` | scan | 1912 | 1117 | 1117 | 2 | 0 | 99.821% | 100.000% | 111 |
| `scanctrl_cdc` | scan | 1014 | 553 | 553 | 22 | 0 | 96.174% | 100.000% | 55 |
| `alu` | comb | 6504 | 4871 | 4871 | 5 | 0 | 99.897% | 100.000% | 161 |
| `branch_unit` | comb | 838 | 672 | 672 | 0 | 0 | 100.000% | 100.000% | 109 |
| `decoder` | comb | 578 | 465 | 465 | 1 | 0 | 99.785% | 100.000% | 66 |
| `forward_unit` | comb | 288 | 231 | 231 | 9 | 0 | 96.250% | 100.000% | 37 |
| `hazard_unit` | comb | 170 | 148 | 148 | 0 | 0 | 100.000% | 100.000% | 30 |
| `imm_gen` | comb | 464 | 421 | 421 | 16 | 0 | 96.339% | 100.000% | 22 |
| **TOTAL / WEIGHTED** | — | **61324** | **36994** | **36979** | **330** | **15** | **99.076%** | **99.959%** | **2219** |

## 2. Transition Coverage: LOC vs LOS (11 scan blocks)
| Block | Raw | LOC FC% | LOC TC% | LOC Vec | LOS FC% | LOS TC% | LOS Vec | dFC% |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| `bira` | 2338 | 56.263% | 100.000% | 72 | 81.568% | 100.000% | 125 | +25.305% |
| `bisr_word_router` | 6134 | 3.843% | 38.372% | 6 | 40.800% | 100.000% | 149 | +36.957% |
| `fail_table` | 6692 | 27.693% | 92.650% | 78 | 88.182% | 100.000% | 316 | +60.489% |
| `jtag_tap_fsm` | 336 | 72.973% | 100.000% | 24 | 79.054% | 100.000% | 31 | +6.081% |
| `pmbist_collect` | 5238 | 62.185% | 95.863% | 246 | 87.279% | 100.000% | 285 | +25.094% |
| `rv32i_csr` | 12936 | 37.818% | 92.885% | 463 | 64.767% | 100.000% | 520 | +26.949% |
| `rv32i_fetch_bpu` | 6010 | 67.202% | 97.664% | 414 | 80.437% | 100.000% | 284 | +13.235% |
| `rv32i_lsu` | 5234 | 62.371% | 100.000% | 350 | 66.134% | 100.000% | 255 | +3.763% |
| `rv32i_trap_ctrl` | 3020 | 60.116% | 100.000% | 46 | 64.593% | 100.000% | 46 | +4.477% |
| `rv32i_uart` | 1912 | 71.408% | 100.000% | 151 | 89.507% | 100.000% | 183 | +18.099% |
| `scanctrl_cdc` | 1014 | 76.190% | 99.805% | 77 | 80.060% | 100.000% | 73 | +3.870% |
| **TOTAL / WEIGHTED** | **50864** | **43.991%** | **95.033%** | **1927** | **70.873%** | **100.000%** | **2267** | **+26.883%** |
