`timescale 1ns/1ps
// Frozen CPU + optional I/D caches. External I/D buses retain the V8 API.
module rv32i_core_bayes_cache #(
    parameter [31:0] RESET_PC = 32'h00000000,
    parameter integer TRACE_ENABLE = 1,
    parameter integer BPU_MODE = 5,
    parameter integer BAYES_INDEX_BITS = 7,
    parameter integer BTB_INDEX_BITS = 6,
    parameter integer ICACHE_ENABLE = 1,
    parameter integer ICACHE_INDEX_BITS = 6,
    parameter [31:0] CACHEABLE_BASE = 32'h0000_0000,
    parameter [31:0] CACHEABLE_LAST = 32'h0000_0fff,
    parameter integer DCACHE_ENABLE = 1,
    parameter integer DCACHE_INDEX_BITS = 6,
    parameter [31:0] DCACHE_BASE = 32'h0000_0000,
    parameter [31:0] DCACHE_LAST = 32'h0000_0fff
)(
    input  wire        clk,
    input  wire        rst_n,

    // Platform-synchronized level-sensitive interrupt inputs.
    input wire irq_software, irq_timer, irq_external,

    // Instruction request channel
    output wire        i_req_valid,
    input  wire        i_req_ready,
    output wire [31:0] i_req_addr,
    // Instruction response channel
    input  wire        i_rsp_valid,
    output wire        i_rsp_ready,
    input  wire [31:0] i_rsp_data,
    input  wire        i_rsp_err,

    // Data request channel: word-aligned bus address, byte strobes
    output wire        d_req_valid,
    input  wire        d_req_ready,
    output wire [31:0] d_req_addr,
    output wire        d_req_write,
    output wire [31:0] d_req_wdata,
    output wire [3:0]  d_req_wstrb,
    // Data response channel
    input  wire        d_rsp_valid,
    output wire        d_rsp_ready,
    input  wire [31:0] d_rsp_rdata,
    input  wire        d_rsp_err,

    // Debug events (NOT a complete RVFI retirement interface)
    output wire        dbg_wb_we,
    output wire [31:0] dbg_wb_pc,
    output wire [4:0]  dbg_wb_rd,
    output wire [31:0] dbg_wb_data,
    output wire        dbg_store_valid,
    output wire [31:0] dbg_store_pc,
    output wire [31:0] dbg_store_addr,
    output wire [31:0] dbg_store_wdata,
    output wire [3:0]  dbg_store_wstrb,
    output wire [2:0]  dbg_store_funct3,
    output wire        dbg_branch_valid,
    output wire        dbg_branch_taken,
    output wire [31:0] dbg_branch_pc,
    output wire        dbg_jump_valid,
    output wire [31:0] dbg_jump_pc,
    output wire [31:0] dbg_jump_target,
    output wire [31:0] dbg_jump_link,
    output wire        dbg_fetch_fault,
    output wire        dbg_lsu_fault,
    output wire [3:0]  dbg_lsu_cause,
    output wire [31:0] dbg_lsu_tval,
    // CSR commit and illegal-access diagnostic events
    output wire        dbg_csr_valid,
    output wire        dbg_csr_illegal,
    output wire [31:0] dbg_csr_pc,
    output wire [11:0] dbg_csr_addr,
    output wire [31:0] dbg_csr_rdata,
    // Minimal successful-retirement event, not yet full RVFI
    output wire        dbg_retire_valid,
    output wire [31:0] dbg_retire_pc,
    output wire [31:0] dbg_retire_instr,
    output wire        dbg_trap_valid,
    output wire [31:0] dbg_trap_pc,
    output wire [31:0] dbg_trap_cause,
    output wire [31:0] dbg_trap_tval,
    output wire [31:0] dbg_trap_target,
    output wire        dbg_mret_valid,
    output wire [31:0] dbg_mret_pc,
    output wire dbg_irq_take,
    output wire dbg_irq_pending,
    output wire [31:0] dbg_resume_pc,

    // Single instruction trace channel, aligned-memory convention.
    output wire rvfi_valid,
    output wire [63:0] rvfi_order,
    output wire [31:0] rvfi_insn,
    output wire rvfi_trap,
    output wire rvfi_halt,
    output wire rvfi_intr,
    output wire [1:0] rvfi_mode,
    output wire [1:0] rvfi_ixl,
    output wire [4:0] rvfi_rs1_addr,
    output wire [4:0] rvfi_rs2_addr,
    output wire [31:0] rvfi_rs1_rdata,
    output wire [31:0] rvfi_rs2_rdata,
    output wire [4:0] rvfi_rd_addr,
    output wire [31:0] rvfi_rd_wdata,
    output wire [31:0] rvfi_pc_rdata,
    output wire [31:0] rvfi_pc_wdata,
    output wire [31:0] rvfi_mem_addr,
    output wire [3:0] rvfi_mem_rmask,
    output wire [3:0] rvfi_mem_wmask,
    output wire [31:0] rvfi_mem_rdata,
    output wire [31:0] rvfi_mem_wdata,
    // EX resolution events for performance accounting (valid on resolve only).
    output wire dbg_bp_resolve, dbg_bp_conditional, dbg_bp_actual_taken,
    output wire dbg_bp_pred_taken, dbg_bp_pred_direction, dbg_bp_hit,
    output wire dbg_bp_miss,
    output wire [31:0] dbg_bp_pc, dbg_bp_pred_next_pc, dbg_bp_actual_next_pc,
    output wire dbg_ic_hit, dbg_ic_miss, dbg_ic_bypass,
    output wire dbg_ic_fill_commit, dbg_ic_fill_abort,
    output wire dbg_dc_load_hit, dbg_dc_load_miss, dbg_dc_store_hit, dbg_dc_store_miss,
    output wire dbg_dc_bypass, dbg_dc_fill_commit, dbg_dc_fill_abort, dbg_dc_store_update
);
    wire core_i_req_valid, core_i_req_ready, core_i_rsp_valid, core_i_rsp_ready, core_i_rsp_err;
    wire [31:0] core_i_req_addr, core_i_rsp_data;
    wire core_d_req_valid, core_d_req_ready, core_d_req_write;
    wire [31:0] core_d_req_addr, core_d_req_wdata;
    wire [3:0] core_d_req_wstrb;
    wire core_d_rsp_valid, core_d_rsp_ready, core_d_rsp_err;
    wire [31:0] core_d_rsp_rdata;
    rv32i_core_bayes #(.RESET_PC(RESET_PC), .TRACE_ENABLE(TRACE_ENABLE),
        .BPU_MODE(BPU_MODE), .BAYES_INDEX_BITS(BAYES_INDEX_BITS), .BTB_INDEX_BITS(BTB_INDEX_BITS)) u_core (
        .clk(clk),
        .rst_n(rst_n),
        .irq_software(irq_software),
        .irq_timer(irq_timer),
        .irq_external(irq_external),
        .i_req_valid(core_i_req_valid),
        .i_req_ready(core_i_req_ready),
        .i_req_addr(core_i_req_addr),
        .i_rsp_valid(core_i_rsp_valid),
        .i_rsp_ready(core_i_rsp_ready),
        .i_rsp_data(core_i_rsp_data),
        .i_rsp_err(core_i_rsp_err),
        .d_req_valid(core_d_req_valid),
        .d_req_ready(core_d_req_ready),
        .d_req_addr(core_d_req_addr),
        .d_req_write(core_d_req_write),
        .d_req_wdata(core_d_req_wdata),
        .d_req_wstrb(core_d_req_wstrb),
        .d_rsp_valid(core_d_rsp_valid),
        .d_rsp_ready(core_d_rsp_ready),
        .d_rsp_rdata(core_d_rsp_rdata),
        .d_rsp_err(core_d_rsp_err),
        .dbg_wb_we(dbg_wb_we),
        .dbg_wb_pc(dbg_wb_pc),
        .dbg_wb_rd(dbg_wb_rd),
        .dbg_wb_data(dbg_wb_data),
        .dbg_store_valid(dbg_store_valid),
        .dbg_store_pc(dbg_store_pc),
        .dbg_store_addr(dbg_store_addr),
        .dbg_store_wdata(dbg_store_wdata),
        .dbg_store_wstrb(dbg_store_wstrb),
        .dbg_store_funct3(dbg_store_funct3),
        .dbg_branch_valid(dbg_branch_valid),
        .dbg_branch_taken(dbg_branch_taken),
        .dbg_branch_pc(dbg_branch_pc),
        .dbg_jump_valid(dbg_jump_valid),
        .dbg_jump_pc(dbg_jump_pc),
        .dbg_jump_target(dbg_jump_target),
        .dbg_jump_link(dbg_jump_link),
        .dbg_fetch_fault(dbg_fetch_fault),
        .dbg_lsu_fault(dbg_lsu_fault),
        .dbg_lsu_cause(dbg_lsu_cause),
        .dbg_lsu_tval(dbg_lsu_tval),
        .dbg_csr_valid(dbg_csr_valid),
        .dbg_csr_illegal(dbg_csr_illegal),
        .dbg_csr_pc(dbg_csr_pc),
        .dbg_csr_addr(dbg_csr_addr),
        .dbg_csr_rdata(dbg_csr_rdata),
        .dbg_retire_valid(dbg_retire_valid),
        .dbg_retire_pc(dbg_retire_pc),
        .dbg_retire_instr(dbg_retire_instr),
        .dbg_trap_valid(dbg_trap_valid),
        .dbg_trap_pc(dbg_trap_pc),
        .dbg_trap_cause(dbg_trap_cause),
        .dbg_trap_tval(dbg_trap_tval),
        .dbg_trap_target(dbg_trap_target),
        .dbg_mret_valid(dbg_mret_valid),
        .dbg_mret_pc(dbg_mret_pc),
        .dbg_irq_take(dbg_irq_take),
        .dbg_irq_pending(dbg_irq_pending),
        .dbg_resume_pc(dbg_resume_pc),
        .rvfi_valid(rvfi_valid),
        .rvfi_order(rvfi_order),
        .rvfi_insn(rvfi_insn),
        .rvfi_trap(rvfi_trap),
        .rvfi_halt(rvfi_halt),
        .rvfi_intr(rvfi_intr),
        .rvfi_mode(rvfi_mode),
        .rvfi_ixl(rvfi_ixl),
        .rvfi_rs1_addr(rvfi_rs1_addr),
        .rvfi_rs2_addr(rvfi_rs2_addr),
        .rvfi_rs1_rdata(rvfi_rs1_rdata),
        .rvfi_rs2_rdata(rvfi_rs2_rdata),
        .rvfi_rd_addr(rvfi_rd_addr),
        .rvfi_rd_wdata(rvfi_rd_wdata),
        .rvfi_pc_rdata(rvfi_pc_rdata),
        .rvfi_pc_wdata(rvfi_pc_wdata),
        .rvfi_mem_addr(rvfi_mem_addr),
        .rvfi_mem_rmask(rvfi_mem_rmask),
        .rvfi_mem_wmask(rvfi_mem_wmask),
        .rvfi_mem_rdata(rvfi_mem_rdata),
        .rvfi_mem_wdata(rvfi_mem_wdata),
        .dbg_bp_resolve(dbg_bp_resolve),
        .dbg_bp_conditional(dbg_bp_conditional),
        .dbg_bp_actual_taken(dbg_bp_actual_taken),
        .dbg_bp_pred_taken(dbg_bp_pred_taken),
        .dbg_bp_pred_direction(dbg_bp_pred_direction),
        .dbg_bp_hit(dbg_bp_hit),
        .dbg_bp_miss(dbg_bp_miss),
        .dbg_bp_pc(dbg_bp_pc),
        .dbg_bp_pred_next_pc(dbg_bp_pred_next_pc),
        .dbg_bp_actual_next_pc(dbg_bp_actual_next_pc)
    );
    rv32i_icache_link #(.ENABLE(ICACHE_ENABLE), .INDEX_BITS(ICACHE_INDEX_BITS),
        .CACHEABLE_BASE(CACHEABLE_BASE), .CACHEABLE_LAST(CACHEABLE_LAST)) u_icache_link (
        .clk(clk), .rst_n(rst_n),
        .cpu_req_valid(core_i_req_valid), .cpu_req_ready(core_i_req_ready), .cpu_req_addr(core_i_req_addr),
        .cpu_rsp_valid(core_i_rsp_valid), .cpu_rsp_ready(core_i_rsp_ready), .cpu_rsp_data(core_i_rsp_data), .cpu_rsp_err(core_i_rsp_err),
        .mem_req_valid(i_req_valid), .mem_req_ready(i_req_ready), .mem_req_addr(i_req_addr),
        .mem_rsp_valid(i_rsp_valid), .mem_rsp_ready(i_rsp_ready), .mem_rsp_data(i_rsp_data), .mem_rsp_err(i_rsp_err),
        .dbg_hit(dbg_ic_hit), .dbg_miss(dbg_ic_miss), .dbg_bypass(dbg_ic_bypass),
        .dbg_fill_commit(dbg_ic_fill_commit), .dbg_fill_abort(dbg_ic_fill_abort)
    );
    generate
        if (DCACHE_ENABLE != 0) begin : g_dcache
            rv32i_dcache #(.INDEX_BITS(DCACHE_INDEX_BITS), .CACHEABLE_BASE(DCACHE_BASE),
                .CACHEABLE_LAST(DCACHE_LAST)) u_dcache (
                .clk(clk), .rst_n(rst_n),
                .cpu_req_valid(core_d_req_valid),
                .cpu_req_ready(core_d_req_ready),
                .cpu_req_addr(core_d_req_addr),
                .cpu_req_write(core_d_req_write),
                .cpu_req_wdata(core_d_req_wdata),
                .cpu_req_wstrb(core_d_req_wstrb),
                .cpu_rsp_valid(core_d_rsp_valid),
                .cpu_rsp_ready(core_d_rsp_ready),
                .cpu_rsp_rdata(core_d_rsp_rdata),
                .cpu_rsp_err(core_d_rsp_err),
                .mem_req_valid(d_req_valid),
                .mem_req_ready(d_req_ready),
                .mem_req_addr(d_req_addr),
                .mem_req_write(d_req_write),
                .mem_req_wdata(d_req_wdata),
                .mem_req_wstrb(d_req_wstrb),
                .mem_rsp_valid(d_rsp_valid),
                .mem_rsp_ready(d_rsp_ready),
                .mem_rsp_rdata(d_rsp_rdata),
                .mem_rsp_err(d_rsp_err),
                .dbg_load_hit(dbg_dc_load_hit),
                .dbg_load_miss(dbg_dc_load_miss),
                .dbg_store_hit(dbg_dc_store_hit),
                .dbg_store_miss(dbg_dc_store_miss),
                .dbg_bypass(dbg_dc_bypass),
                .dbg_fill_commit(dbg_dc_fill_commit),
                .dbg_fill_abort(dbg_dc_fill_abort),
                .dbg_store_update(dbg_dc_store_update)
            );
        end else begin : g_dcache_direct
            wire [95:0] _unused_dcfg = {DCACHE_INDEX_BITS, DCACHE_BASE, DCACHE_LAST};
            assign d_req_valid = core_d_req_valid;
            assign core_d_req_ready = d_req_ready;
            assign d_req_addr = core_d_req_addr;
            assign d_req_write = core_d_req_write;
            assign d_req_wdata = core_d_req_wdata;
            assign d_req_wstrb = core_d_req_wstrb;
            assign core_d_rsp_valid = d_rsp_valid;
            assign d_rsp_ready = core_d_rsp_ready;
            assign core_d_rsp_rdata = d_rsp_rdata;
            assign core_d_rsp_err = d_rsp_err;
            assign dbg_dc_load_hit = 1'b0;
            assign dbg_dc_load_miss = 1'b0;
            assign dbg_dc_store_hit = 1'b0;
            assign dbg_dc_store_miss = 1'b0;
            assign dbg_dc_bypass = rst_n && core_d_req_valid && core_d_req_ready;
            assign dbg_dc_fill_commit = 1'b0;
            assign dbg_dc_fill_abort = 1'b0;
            assign dbg_dc_store_update = 1'b0;
        end
    endgenerate
endmodule
