# 测试数据与统计口径

本页由仓库内的 36 份覆盖率报告生成，反映已有实验记录；本次文档整理没有重新执行 ATPG 或门级仿真。

![故障覆盖率与测试覆盖率](assets/coverage-summary.svg)

## 汇总结果

| 模型 | 模块数 | 原始故障 | 结构合格故障 | TC 分母 | 检出 | 冗余 | 未检出 | 压缩向量 | FC | TC |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| SA | 14 | 61,324 | 37,324 | 36,994 | 36,979 | 330 | 15 | 2,219 | 99.076% | 99.959% |
| LOC | 11 | 50,864 | 39,754 | 18,402 | 17,488 | 21,352 | 914 | 1,927 | 43.991% | 95.033% |
| LOS | 11 | 50,864 | 39,754 | 28,175 | 28,175 | 11,579 | 0 | 2,267 | 70.873% | 100.000% |

## 如何理解这些数字

- **Raw**：报告中的原始故障数量，尚未应用全部排除及折叠规则。
- **FC（fault coverage）** = `detected / structural_eligible × 100%`。
- **TC（test coverage）** = `detected / denominator × 100%`，其中 `denominator = structural_eligible − redundant`。
- 汇总 FC、TC 由故障计数求和后计算，不能直接平均模块百分比；SA 启用故障折叠，transition 禁用故障折叠。
- 100% TC 只表示当前模型及排除策略下的可测试故障已检出；不代表全芯片 100% FC 或完成流片签核。
- 向量数来自报告中的 `vector_count`，为压缩后数量；下载包保存的导出向量为压缩前 `raw_vectors`。

## LOC 与 LOS 对比

LOC（Launch-on-Capture）通过功能捕获时钟发射跃迁；LOS（Launch-on-Shift）通过最后一次扫描移位发射跃迁，再捕获响应。两者的可激活故障集合和已证明冗余故障数可能不同。

在同一组 11 个模块中，LOS 的汇总 FC 比 LOC 高 **26.883 个百分点**；压缩向量由 **1,927** 增至 **2,267**。该差值使用原始计数计算后取三位小数。

![各模块 LOC/LOS 故障覆盖率](assets/transition-by-block.svg)

提升最大的模块是 `fail_table`，其后为 `bisr_word_router`。这是当前块级模型的实验结果，不能直接推广为任意设计的收益。LOS 还需要满足 `scan_en` 的高速时序约束，当前报告没有提供这项 STA 签核证据。

## SA 剩余故障

SA 共剩余 15 个 `never_attempted` 故障：`rv32i_csr` 13 个、`rv32i_trap_ctrl` 2 个。两份报告均记录 `atpg_terminal: MAX_ROUNDS`、`atpg_rounds: 20`、`atpg_timeout: 0`。这些故障没有被证明不可测试；继续实验应记录新的参数及报告。

## 逐模块数据与来源

| 模型 | 模块 / 原始报告 | 检出 / TC 分母 | 冗余 | 未检出 | FC | TC | 压缩向量 |
|---|---|---:|---:|---:|---:|---:|---:|
| SA | [bisr2_core](../atpg/reports/sa/bisr2_core_sa_coverage.rpt) | 11614 / 11614 | 177 | 0 | 98.499% | 100.000% | 675 |
| SA | [jtag_tap_fsm](../atpg/reports/sa/jtag_tap_fsm_sa_coverage.rpt) | 226 / 226 | 5 | 0 | 97.835% | 100.000% | 16 |
| SA | [rv32i_csr](../atpg/reports/sa/rv32i_csr_sa_coverage.rpt) | 7770 / 7783 | 50 | 13 | 99.196% | 99.833% | 381 |
| SA | [rv32i_fetch_bpu](../atpg/reports/sa/rv32i_fetch_bpu_sa_coverage.rpt) | 3665 / 3665 | 33 | 0 | 99.108% | 100.000% | 175 |
| SA | [rv32i_lsu](../atpg/reports/sa/rv32i_lsu_sa_coverage.rpt) | 3071 / 3071 | 9 | 0 | 99.708% | 100.000% | 281 |
| SA | [rv32i_trap_ctrl](../atpg/reports/sa/rv32i_trap_ctrl_sa_coverage.rpt) | 2155 / 2157 | 1 | 2 | 99.861% | 99.907% | 100 |
| SA | [rv32i_uart](../atpg/reports/sa/rv32i_uart_sa_coverage.rpt) | 1117 / 1117 | 2 | 0 | 99.821% | 100.000% | 111 |
| SA | [scanctrl_cdc](../atpg/reports/sa/scanctrl_cdc_sa_coverage.rpt) | 553 / 553 | 22 | 0 | 96.174% | 100.000% | 55 |
| SA | [alu](../atpg/reports/comb/alu_sa_coverage.rpt) | 4871 / 4871 | 5 | 0 | 99.897% | 100.000% | 161 |
| SA | [branch_unit](../atpg/reports/comb/branch_unit_sa_coverage.rpt) | 672 / 672 | 0 | 0 | 100.000% | 100.000% | 109 |
| SA | [decoder](../atpg/reports/comb/decoder_sa_coverage.rpt) | 465 / 465 | 1 | 0 | 99.785% | 100.000% | 66 |
| SA | [forward_unit](../atpg/reports/comb/forward_unit_sa_coverage.rpt) | 231 / 231 | 9 | 0 | 96.250% | 100.000% | 37 |
| SA | [hazard_unit](../atpg/reports/comb/hazard_unit_sa_coverage.rpt) | 148 / 148 | 0 | 0 | 100.000% | 100.000% | 30 |
| SA | [imm_gen](../atpg/reports/comb/imm_gen_sa_coverage.rpt) | 421 / 421 | 16 | 0 | 96.339% | 100.000% | 22 |
| LOC | [bira](../atpg/reports/tr/bira_tr_coverage.rpt) | 1105 / 1105 | 859 | 0 | 56.263% | 100.000% | 72 |
| LOC | [bisr_word_router](../atpg/reports/tr/bisr_word_router_tr_coverage.rpt) | 198 / 516 | 4636 | 318 | 3.843% | 38.372% | 6 |
| LOC | [fail_table](../atpg/reports/tr/fail_table_tr_coverage.rpt) | 1563 / 1687 | 3957 | 124 | 27.693% | 92.650% | 78 |
| LOC | [jtag_tap_fsm](../atpg/reports/tr/jtag_tap_fsm_tr_coverage.rpt) | 216 / 216 | 80 | 0 | 72.973% | 100.000% | 24 |
| LOC | [pmbist_collect](../atpg/reports/tr/pmbist_collect_tr_coverage.rpt) | 2317 / 2417 | 1309 | 100 | 62.185% | 95.863% | 246 |
| LOC | [rv32i_csr](../atpg/reports/tr/rv32i_csr_tr_coverage.rpt) | 4008 / 4315 | 6283 | 307 | 37.818% | 92.885% | 463 |
| LOC | [rv32i_fetch_bpu](../atpg/reports/tr/rv32i_fetch_bpu_tr_coverage.rpt) | 2676 / 2740 | 1242 | 64 | 67.202% | 97.664% | 414 |
| LOC | [rv32i_lsu](../atpg/reports/tr/rv32i_lsu_tr_coverage.rpt) | 2536 / 2536 | 1530 | 0 | 62.371% | 100.000% | 350 |
| LOC | [rv32i_trap_ctrl](../atpg/reports/tr/rv32i_trap_ctrl_tr_coverage.rpt) | 1343 / 1343 | 891 | 0 | 60.116% | 100.000% | 46 |
| LOC | [rv32i_uart](../atpg/reports/tr/rv32i_uart_tr_coverage.rpt) | 1014 / 1014 | 406 | 0 | 71.408% | 100.000% | 151 |
| LOC | [scanctrl_cdc](../atpg/reports/tr/scanctrl_cdc_tr_coverage.rpt) | 512 / 513 | 159 | 1 | 76.190% | 99.805% | 77 |
| LOS | [bira](../atpg/reports/los/bira_los_coverage.rpt) | 1602 / 1602 | 362 | 0 | 81.568% | 100.000% | 125 |
| LOS | [bisr_word_router](../atpg/reports/los/bisr_word_router_los_coverage.rpt) | 2102 / 2102 | 3050 | 0 | 40.800% | 100.000% | 149 |
| LOS | [fail_table](../atpg/reports/los/fail_table_los_coverage.rpt) | 4977 / 4977 | 667 | 0 | 88.182% | 100.000% | 316 |
| LOS | [jtag_tap_fsm](../atpg/reports/los/jtag_tap_fsm_los_coverage.rpt) | 234 / 234 | 62 | 0 | 79.054% | 100.000% | 31 |
| LOS | [pmbist_collect](../atpg/reports/los/pmbist_collect_los_coverage.rpt) | 3252 / 3252 | 474 | 0 | 87.279% | 100.000% | 285 |
| LOS | [rv32i_csr](../atpg/reports/los/rv32i_csr_los_coverage.rpt) | 6864 / 6864 | 3734 | 0 | 64.767% | 100.000% | 520 |
| LOS | [rv32i_fetch_bpu](../atpg/reports/los/rv32i_fetch_bpu_los_coverage.rpt) | 3203 / 3203 | 779 | 0 | 80.437% | 100.000% | 284 |
| LOS | [rv32i_lsu](../atpg/reports/los/rv32i_lsu_los_coverage.rpt) | 2689 / 2689 | 1377 | 0 | 66.134% | 100.000% | 255 |
| LOS | [rv32i_trap_ctrl](../atpg/reports/los/rv32i_trap_ctrl_los_coverage.rpt) | 1443 / 1443 | 791 | 0 | 64.593% | 100.000% | 46 |
| LOS | [rv32i_uart](../atpg/reports/los/rv32i_uart_los_coverage.rpt) | 1271 / 1271 | 149 | 0 | 89.507% | 100.000% | 183 |
| LOS | [scanctrl_cdc](../atpg/reports/los/scanctrl_cdc_los_coverage.rpt) | 538 / 538 | 134 | 0 | 80.060% | 100.000% | 73 |

## 更新与复核

在仓库根目录执行（仅需 Python 标准库）：

```sh
python scripts/docs/generate_results.py
```

脚本检查每份报告的计数关系及 FC，重新生成本页、[CSV 数据](coverage_data.csv)和两张 SVG 图。原始实验报告不作修改。范围和验证限制见 [limitations.md](limitations.md)。
