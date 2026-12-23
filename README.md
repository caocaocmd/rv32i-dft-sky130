# RV32I SoC DFT & Hierarchical ATPG on Sky130

Open-source DFT flow for `rv32i_core_bayes` and Sky130 SRAM BISR/MBIST using Yosys, Verilator, and faultflow.

## 项目简介

面向 RV32I SoC 与 Sky130 存储器接口的可测试性研究项目，覆盖 **CPU 功能 RTL、SRAM 自测与字级修复、JTAG/Scan 访问、分层 ATPG**。仓库保留源码、配置、覆盖率报告与测试向量，便于核对实验结果和继续复现。

### 项目组成

```mermaid
flowchart TB
    PROJECT["RV32I DFT · Sky130"]
    PROJECT --> SOC["功能 SoC<br/>RV32I / Bayes BPU / I-D Cache / 外设"]
    PROJECT --> MEM["Memory DFT<br/>MBIST / 故障收集 / BIRA / 字级 BISR"]
    PROJECT --> ACCESS["测试访问与验证<br/>JTAG / iJTAG / CDC / Capture CUT"]
    PROJECT --> ATPG["分层 ATPG<br/>SA / LOC / LOS"]
    SOC --> R1["rtl/soc"]
    MEM --> R2["rtl/dft_bisr"]
    ACCESS --> R3["rtl/dft + verif/scanctrl11_sram_tap_e2e"]
    ATPG --> R4["atpg/configs + reports + patterns"]
```

该图表示仓库组织。功能 SoC 和 Memory/TAP 验证具有各自的顶层与验证边界；实际模块关系见 [架构与数据路径](docs/architecture.md)。

| 组成 | 主要内容 | 阅读入口 |
|---|---|---|
| RV32I SoC | CPU、分支预测、Cache、CSR/异常、UART/GPIO/定时器 | [SoC 顶层](rtl/soc/top/rv32i_soc_stage4.v) |
| SRAM DFT | March 自测、最多 4 个故障字收集、4 个备用字重映射、修复后复测 | [BISR 启动控制](rtl/dft_bisr/bisr2_core.v) |
| JTAG / Scan | TAP、SIB/TDR、跨时钟控制、扫描与捕获访问 | [验证包说明](verif/scanctrl11_sram_tap_e2e/README.md) |
| 分层 ATPG | SA：8 个 Scan + 6 个组合模块；LOC/LOS：各 11 个 Scan 模块 | [复现步骤](docs/reproduce.md) |

### 测试结果概览

![SA、LOC、LOS 覆盖率汇总](docs/assets/coverage-summary.svg)

图表由仓库中 **36 份原始覆盖率报告**生成。SA 的检出 / 可测试故障数为 **36,979 / 36,994**；LOC 到 LOS 的汇总 FC 从 **43.991%** 提升至 **70.873%**，按原始计数计算提升 **26.883 个百分点**。FC 衡量结构合格故障中的检出比例，TC 的分母进一步排除已证明冗余故障；两者均以故障计数加权。

当前数据属于块级 ATPG 实验，使用内部故障仿真；100% TC 不代表全芯片 100% FC 或流片签核。本次补充文档仅复核已有报告，未重新运行硬件仿真。详见 [数据、逐模块对比与统计口径](docs/results.md) 和 [工程限制](docs/limitations.md)。

<details>
<summary>查看 11 个模块的 LOC / LOS 对比</summary>

![逐模块 Transition FC 对比](docs/assets/transition-by-block.svg)

</details>

### 目录导航

```text
rtl/soc/                         RV32I CPU、Cache、BPU 与外设
rtl/dft_bisr/                    MBIST、故障表、BIRA、BISR
rtl/dft/                         JTAG、iJTAG、Scan 与捕获逻辑
atpg/configs/                    各模块 ATPG 配置
atpg/reports/                    SA / LOC / LOS 原始覆盖率报告
atpg/patterns/                   样例向量及完整向量压缩包
verif/scanctrl11_sram_tap_e2e/    冻结 RTL 与 SRAM/TAP 联合验证
firmware/                       SoC ROM 初始化数据
scripts/atpg/                   ATPG 执行脚本
scripts/docs/                   数据汇总与 SVG 图表生成脚本
docs/                           架构、数据、复现与限制说明
```

## Key Results
- **Stuck-at (14 blocks: 8 scan + 6 comb)**: 99.076% FC / 99.959% TC (36,979 / 36,994; 2,219 compacted vectors)
- **Transition LOC (11 scan blocks)**: 43.991% FC / 95.033% TC (1,927 compacted vectors)
- **Transition LOS (11 scan blocks)**: 70.873% FC / 100.000% TC (+26.883 percentage points FC over LOC; 2,267 compacted vectors)
- **Scope**: 100% TC applies per block under each fault model and exclusion policy, not flat full-chip 100% FC.
- **Patterns**: `--export-patterns` writes pre-compaction `raw_vectors`, while `.rpt` reports compacted `vector_count`. Full patterns are available in [rv32i-dft-sky130-patterns.zip](atpg/patterns/rv32i-dft-sky130-patterns.zip).

## Documentation
- [结构图与模块说明](docs/architecture.md) | [测试数据与图表](docs/results.md) | [CSV 数据](docs/coverage_data.csv) | [Reproduce](docs/reproduce.md) | [Limitations](docs/limitations.md) | [LICENSE](LICENSE)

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

`dFC (pp)` is computed from fault counts before rounding, in percentage points.
| Block | Raw | LOC FC% | LOC TC% | LOC Vec | LOS FC% | LOS TC% | LOS Vec | dFC (pp) |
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
