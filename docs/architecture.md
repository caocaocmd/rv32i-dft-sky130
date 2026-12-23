# 项目结构与 DFT 架构

本项目包含 RV32I 功能 SoC、SRAM 自测与字级修复、JTAG/Scan 访问及分层 ATPG 实验。下图分别描述各实现范围。`rv32i_soc_stage4` 直接实例化 CPU/Cache 和总线模块，未直接实例化 `bisr2_core` 或 JTAG 顶层；SRAM 与 TAP 的联合验证位于独立的 SCANCTRL11 测试包。

## 1. 功能 SoC

```mermaid
flowchart TB
    subgraph SOC["rv32i_soc_stage4 · 功能 SoC"]
        subgraph CPU["rv32i_core_bayes_cache"]
            CORE["RV32I Core<br/>ALU / Decode / Forward / Hazard"]
            BPU["Fetch / Bayes BPU"]
            CSR["CSR / Trap"]
            LSU["Load / Store Unit"]
            IC["I-Cache Link"]
            DC["D-Cache · 可选"]
            BPU <--> CORE
            CSR <--> CORE
            CORE <--> LSU
            CORE <--> IC
            LSU <--> DC
        end
        BUS["rv32i_soc_bus_irq<br/>指令 / 数据请求与响应"]
        MEM["ROM / RAM"]
        IO["GPIO / UART"]
        IRQ["Machine Timer / IRQ Controller"]
        IC <-->|"I 通道"| BUS
        DC <-->|"D 通道"| BUS
        BUS <--> MEM
        BUS <--> IO
        BUS <--> IRQ
        IRQ -->|"timer / external interrupt"| CSR
    end
    FW["firmware/stage5_o2_firmware.hex"] -.->|"ROM 初始化"| MEM
```

CPU 的取指和访存分别通过 I/D 通道访问总线，Cache 包装层保留请求/响应接口。CSR 与 Trap 逻辑处理控制状态及异常/中断；GPIO、UART、定时器由 SoC 总线模块连接。图中的 CPU 内部框用于功能分组，并非逐级 RTL 网表。

实现依据：[SoC 顶层](../rtl/soc/top/rv32i_soc_stage4.v)、[CPU/Cache 包装](../rtl/soc/cache/rv32i_core_bayes_cache.v)、[总线与外设](../rtl/soc/periph/rv32i_soc_bus_irq.v)。

## 2. SRAM MBIST / BIRA / BISR 数据路径

```mermaid
flowchart LR
    CTRL["bisr2_core<br/>启动控制 FSM"]
    MARCH["pmbist2 / pmbist_collect<br/>March 读写与响应比较"]
    FAIL["fail_table<br/>去重故障地址 + 位掩码"]
    BIRA["bira<br/>检查容量并提交映射"]
    FUNC["功能访问接口<br/>func_req / addr / data"]
    ROUTER["bisr_word_router<br/>地址命中与字节写掩码"]
    SRAM["主 SRAM 接口<br/>1024 × 32 bit"]
    SPARE["4 × 32 bit<br/>外部备用字寄存器"]
    CTRL -->|"配置 / 启动"| MARCH
    MARCH -->|"mismatch"| FAIL
    FAIL -->|"故障表"| BIRA
    BIRA -->|"map_valid / addresses"| ROUTER
    MARCH -->|"测试请求"| ROUTER
    FUNC -->|"仅 RUN 放行"| ROUTER
    ROUTER <--> SRAM
    ROUTER <--> SPARE
    ROUTER -->|"读响应"| MARCH
    BIRA -->|"done / reason"| CTRL
```

MBIST 根据 March 程序生成地址、数据和读写操作；读值与期望值比较后形成故障地址和位掩码。`fail_table` 合并同一逻辑地址的失效信息，BIRA 检查容量、重复地址及表项有效性，然后一次性提交修复映射。Router 将命中的逻辑字访问转发至备用寄存器，其余访问主 SRAM。

| 参数 / 行为 | 当前实现 | 依据 |
|---|---|---|
| 存储接口 | 10 位字地址、32 位数据，即 1024 字 / 4 KiB | `bisr2_core` / `bisr_word_router` |
| 写掩码 | 4 位，每位控制 1 字节 | `bisr_word_router` |
| 故障表 | 默认最多 4 个不同逻辑字地址，同地址掩码合并 | `fail_table` |
| 修复容量 | 最多 4 个逻辑字，备用数据为 4 × 32 bit 寄存器 | `bira` / `bisr_word_router` |
| March 程序 | 引擎最多 8 个元素，每地址最多 2 个操作；启动控制配置 6 个元素 | `pmbist_collect` / `bisr2_core` |
| 读响应假设 | 同步单周期存储器读；测试引擎无 stall 协议 | `pmbist_collect` |
| 修复性质 | 复位启动时破坏性测试、一次分配、映射后完整复测 | `bisr2_core` |

这是外部逻辑字重映射；没有物理行/列冗余分配或熔丝持久化。复位会重新启动流程，不能据此宣称支持保留数据的在线修复。

实现依据：[启动控制](../rtl/dft_bisr/bisr2_core.v)、[MBIST](../rtl/dft_bisr/pmbist_collect.v)、[故障表](../rtl/dft_bisr/fail_table.v)、[BIRA](../rtl/dft_bisr/bira.v)、[Router](../rtl/dft_bisr/bisr_word_router.v)。

## 3. 启动修复状态流程

```mermaid
flowchart TD
    RESET["复位"] --> CFG["CFG · 装载 6 个 March 元素"]
    CFG --> RAW["RAW_START / RAW_WAIT<br/>原始存储器测试"]
    RAW -->|"配置错误"| LOCK["LOCK<br/>boot_fail = 1"]
    RAW -->|"测试结束"| ALLOC["ALLOC_START / ALLOC_WAIT<br/>分配备用字 / 提交映射"]
    ALLOC -->|"映射无效或不可修复"| LOCK
    ALLOC -->|"有效映射，含无故障情况"| RETEST["RETEST_START / RETEST_WAIT<br/>启用映射后完整复测"]
    RETEST -->|"仍有故障 / 配置错误 / 溢出"| LOCK
    RETEST -->|"复测通过"| RUN["RUN<br/>boot_ready = 1，开放功能访问"]
```

`boot_done` 在 RUN 或 LOCK 时有效；`boot_busy` 表示流程尚未结束。功能请求只有在 RUN 状态才放行。故障表溢出、BIRA 拒绝映射或复测失败均保持锁定，具体原因由状态输出提供。

## 4. JTAG / Scan 与验证范围

```mermaid
flowchart LR
    HOST["测试端<br/>TCK / TMS / TDI"] --> TAP["JTAG TAP FSM"]
    TAP --> IJTAG["iJTAG SIB / TDR<br/>仪器选择与控制"]
    IJTAG --> CDC["Scan 控制 / CDC<br/>模式、复位及捕获控制"]
    CDC --> CUT["访问适配 / Capture CUT"]
    CUT --> RESP["扫描响应 / 状态读回"]
    RESP -->|"TDO"| HOST
    MEM["Memory 分区<br/>SRAM 行为模型"] -.->|"ready / 状态"| CDC
```

上图描述测试访问的功能链路，跨时钟控制及存储器就绪状态参与捕获许可。独立的 [SCANCTRL11 验证包](../verif/scanctrl11_sram_tap_e2e/README.md)包含冻结 RTL、动态 SRAM 行为模型和 TAP-to-Capture 测试；它与逐模块 ATPG 报告是不同的验证范围。本次文档更新未重新运行该测试包。

## 5. 分层 ATPG 流程

```mermaid
flowchart LR
    RTL["按模块选取 RTL"] --> MAP["Yosys / Sky130 映射"]
    MAP --> KIND{"模块类型"}
    KIND -->|"时序模块"| SCAN["Scan 插入 / techmap<br/>scan-check"]
    KIND -->|"组合模块"| COMB["无 Scan 的组合 ATPG"]
    SCAN --> MODEL["SA / Transition LOC / LOS"]
    COMB --> SA["Stuck-at"]
    MODEL --> SIM["ATPG + 内部故障仿真"]
    SA --> SIM
    SIM --> OUT["覆盖率 .rpt<br/>原始导出 .test"]
    OUT --> DOC["报告汇总 / CSV / 图表"]
```

SA 覆盖 8 个 Scan 模块和 6 个组合模块；LOC/LOS 各覆盖 11 个 Scan 模块。不同模型的模块集合不完全相同，尤其不能把 14 个 SA 模块和 11 个 transition 模块视作同一集合。

原架构记录还给出了全核 Scan 实验的 8 条链、4,393 个 FF、21,850 个单元，以及扁平 ATPG 的内存限制。当前仓库未附这些数字对应的独立全核运行日志，因此本页图表只统计可逐项追溯的块级 `.rpt` 数据。

参见：[测试数据与原始报告](results.md)、[复现说明](reproduce.md)、[工程限制](limitations.md)。
