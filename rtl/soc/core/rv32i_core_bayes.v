`timescale 1ns/1ps
// RV32I in-order five-stage core, external independent valid/ready I/D buses.
// CSR instructions execute on a serialized commit path after draining older stages.
// Precise synchronous traps, MRET, and level-sensitive machine IRQs.
// Memories and adapters are external to this core.
module rv32i_core_bayes #(
    parameter [31:0] RESET_PC = 32'h00000000,
    parameter integer TRACE_ENABLE = 1,
    parameter integer BPU_MODE = 5,
    parameter integer BAYES_INDEX_BITS = 7,
    parameter integer BTB_INDEX_BITS = 6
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
    output wire [31:0] dbg_bp_pc, dbg_bp_pred_next_pc, dbg_bp_actual_next_pc
);
    localparam [31:0] NOP = 32'h00000013;

    // IF: one-outstanding fetch engine; redirect drains wrong-path response.
    wire        fetch_valid;
    wire        fetch_ready;
    wire [31:0] fetch_pc, fetch_instr;
    wire        fetch_error;
    wire        redirect;
    wire [31:0] redirect_target;
    wire [31:0] bp_next_pc, fetch_pred_next;
    wire [15:0] bp_index, fetch_pred_index;
    wire bp_taken, bp_direction, bp_hit;
    wire fetch_pred_taken, fetch_pred_direction, fetch_pred_hit;
    wire bp_update_valid;
    wire [31:0] bp_update_pc, bp_update_target;
    wire bp_update_conditional, bp_update_taken;
    wire [15:0] bp_update_index;
    rv32i_branch_predictor_bayes #(.MODE(BPU_MODE), .INDEX_BITS(BAYES_INDEX_BITS),
        .BTB_INDEX_BITS(BTB_INDEX_BITS)) u_bpu (
        .clk(clk), .rst_n(rst_n), .query_valid(i_req_valid), .query_pc(i_req_addr),
        .query_fire(i_req_valid && i_req_ready),
        .pred_btb_hit(bp_hit), .pred_direction_taken(bp_direction), .pred_taken(bp_taken),
        .pred_next_pc(bp_next_pc), .pred_meta(bp_index),
        .update_valid(bp_update_valid), .update_pc(bp_update_pc),
        .update_conditional(bp_update_conditional), .update_taken(bp_update_taken),
        .update_target(bp_update_target), .update_meta(bp_update_index)
    );
    rv32i_fetch_bpu #(.RESET_PC(RESET_PC), .PHT_INDEX_BITS(16),
        .PRED_PIPELINED(BPU_MODE!=1)) u_fetch_unit (
        .clk(clk), .rst_n(rst_n),
        .i_req_valid(i_req_valid), .i_req_ready(i_req_ready),
        .i_req_addr(i_req_addr),
        .i_rsp_valid(i_rsp_valid), .i_rsp_ready(i_rsp_ready),
        .i_rsp_data(i_rsp_data), .i_rsp_err(i_rsp_err),
        .fetch_valid(fetch_valid), .fetch_ready(fetch_ready),
        .fetch_pc(fetch_pc), .fetch_instr(fetch_instr),
        .fetch_error(fetch_error),
        .predict_next_pc(bp_next_pc), .predict_index(bp_index),
        .predict_taken(bp_taken), .predict_direction(bp_direction), .predict_hit(bp_hit),
        .fetch_pred_next_pc(fetch_pred_next), .fetch_pred_index(fetch_pred_index),
        .fetch_pred_taken(fetch_pred_taken), .fetch_pred_direction(fetch_pred_direction),
        .fetch_pred_hit(fetch_pred_hit),
        .redirect_valid(redirect), .redirect_pc(redirect_target)
    );

    // IF/ID registers.
    reg        if_id_valid;
    reg [31:0] if_id_pc, if_id_instr;
    reg        if_id_error;
    reg [31:0] if_id_pred_next;
    reg [15:0] if_id_pred_index;
    reg [2:0] if_id_pred_flags;

    // Decode and register-file ports identical to the original pipeline.
    wire [4:0] dec_rs1, dec_rs2, dec_rd;
    wire [3:0] dec_alu_op;
    wire [2:0] dec_imm_sel;
    wire dec_alu_src, dec_regwrite, dec_memread, dec_memwrite;
    wire dec_branch, dec_jump, dec_jalr, dec_lui, dec_auipc, dec_illegal;
    decoder u_decoder (
        .instr(if_id_instr),
        .rs1_addr(dec_rs1), .rs2_addr(dec_rs2), .rd_addr(dec_rd),
        .alu_op(dec_alu_op), .imm_sel(dec_imm_sel),
        .alu_src(dec_alu_src), .reg_write(dec_regwrite),
        .mem_read(dec_memread), .mem_write(dec_memwrite),
        .branch(dec_branch), .jump(dec_jump), .jalr(dec_jalr),
        .lui(dec_lui), .auipc(dec_auipc), .illegal_instr(dec_illegal)
    );
    wire [31:0] imm_d;
    imm_gen u_immgen (.instr(if_id_instr), .imm_sel(dec_imm_sel), .imm(imm_d));

    wire is_rtype_d, is_itype_d, is_load_d, is_store_d;
    wire is_branch_d, is_jal_d, is_jalr_d, is_lui_d, is_auipc_d;
    wire supported_d, use_rs1_d, use_rs2_d;
    // Decode SYSTEM/CSR here, leaving the legacy decoder unchanged.
    wire is_csr_d = !if_id_error && if_id_instr[6:0] == 7'b1110011 &&
                   if_id_instr[14:12] != 3'b000 &&
                   if_id_instr[14:12] != 3'b100;
    wire csr_issue, csr_legal_commit, csr_illegal;
    wire is_ecall_d  = !if_id_error && if_id_instr == 32'h00000073;
    wire is_ebreak_d = !if_id_error && if_id_instr == 32'h00100073;
    wire is_mret_d   = !if_id_error && if_id_instr == 32'h30200073;
    // FENCE serialized; bus responses must mean ordered/visible completion.
    // FENCE.I is absent.
    wire is_fence_d  = !if_id_error && if_id_instr[6:0] == 7'b0001111 &&
                       if_id_instr[14:12] == 3'b000;
    wire fetch_misaligned_d = (if_id_pc[1:0] != 2'b00);
    wire id_fault_d = if_id_valid && (fetch_misaligned_d || if_id_error ||
                     is_ecall_d || is_ebreak_d ||
                     (is_csr_d ? csr_illegal :
                      !(supported_d || is_mret_d || is_fence_d)));
    wire id_serial = if_id_valid && (is_csr_d || is_mret_d || is_fence_d || id_fault_d);
    wire [31:0] csr_rdata;
    wire [4:0] csr_rd_d = if_id_instr[11:7];
    assign is_rtype_d = if_id_instr[6:0] == 7'b0110011;
    assign is_itype_d = if_id_instr[6:0] == 7'b0010011;
    assign is_load_d = (if_id_instr[6:0] == 7'b0000011) && dec_memread;
    assign is_store_d = (if_id_instr[6:0] == 7'b0100011) && dec_memwrite;
    assign is_branch_d = (if_id_instr[6:0] == 7'b1100011) && dec_branch;
    assign is_jal_d = (if_id_instr[6:0] == 7'b1101111) && dec_jump && !dec_jalr;
    assign is_jalr_d = (if_id_instr[6:0] == 7'b1100111) && dec_jump && dec_jalr;
    assign is_lui_d = (if_id_instr[6:0] == 7'b0110111) && dec_lui;
    assign is_auipc_d = (if_id_instr[6:0] == 7'b0010111) && dec_auipc;
    assign supported_d = !if_id_error && !dec_illegal &&
            (is_rtype_d || is_itype_d || is_load_d || is_store_d ||
             is_branch_d || is_jal_d || is_jalr_d || is_lui_d || is_auipc_d);
    assign use_rs1_d = supported_d && !is_jal_d && !is_lui_d && !is_auipc_d;
    assign use_rs2_d = supported_d && (is_rtype_d || is_store_d || is_branch_d);

    // MEM/WB register, declared ahead of register-file bypass logic.
    reg mem_wb_valid;
    reg [31:0] mem_wb_pc, mem_wb_data, mem_wb_instr;
    reg [4:0]  mem_wb_rd;
    reg        mem_wb_regwrite;
    wire normal_wb_we = rst_n && mem_wb_valid && mem_wb_regwrite && (mem_wb_rd != 5'd0);
    // CSR and normal WB cannot collide: CSR waits for MEM/WB to empty.
    wire wb_we = normal_wb_we || (csr_legal_commit && csr_rd_d != 5'd0);
    wire [4:0] wb_rd = csr_legal_commit ? csr_rd_d : mem_wb_rd;
    wire [31:0] wb_data = csr_legal_commit ? csr_rdata : mem_wb_data;
    wire [31:0] rs1_data_d, rs2_data_d;
    regfile u_regfile (
        .clk(clk), .rst_n(rst_n), .we(wb_we),
        .waddr(wb_rd), .wdata(wb_data),
        .raddr1(is_csr_d ? if_id_instr[19:15] : dec_rs1), .raddr2(dec_rs2),
        .rdata1(rs1_data_d), .rdata2(rs2_data_d)
    );
    wire id_bypass_a = if_id_valid && use_rs1_d && normal_wb_we &&
                      (dec_rs1 != 5'd0) && (dec_rs1 == mem_wb_rd);
    wire id_bypass_b = if_id_valid && use_rs2_d && normal_wb_we &&
                      (dec_rs2 != 5'd0) && (dec_rs2 == mem_wb_rd);
    wire [31:0] src1_d = id_bypass_a ? mem_wb_data : rs1_data_d;
    wire [31:0] src2_d = id_bypass_b ? mem_wb_data : rs2_data_d;

    // ID/EX pipeline register.
    reg id_ex_valid;
    reg [31:0] id_ex_pc, id_ex_a, id_ex_breg, id_ex_imm;
    reg [3:0]  id_ex_alu_op;
    reg        id_ex_alu_src, id_ex_regwrite, id_ex_memread, id_ex_memwrite;
    reg [4:0]  id_ex_rd, id_ex_rs1, id_ex_rs2;
    reg        id_ex_use_rs1, id_ex_use_rs2;
    reg        id_ex_branch, id_ex_jump, id_ex_jalr, id_ex_lui, id_ex_auipc;
    reg [2:0]  id_ex_funct3;
    reg [31:0] id_ex_instr;
    reg [31:0] id_ex_pred_next;
    reg [15:0] id_ex_pred_index;
    reg [2:0] id_ex_pred_flags;

    wire load_use_stall;
    hazard_unit u_hazard (
        .id_valid(if_id_valid && supported_d),
        .id_rs1(dec_rs1), .id_rs2(dec_rs2),
        .id_use_rs1(use_rs1_d), .id_use_rs2(use_rs2_d),
        .ex_valid(id_ex_valid), .ex_memread(id_ex_memread),
        .ex_rd(id_ex_rd), .stall(load_use_stall)
    );

    // EX/MEM register.
    reg ex_mem_valid;
    reg [31:0] ex_mem_pc, ex_mem_result, ex_mem_store_data, ex_mem_wb_value;
    reg [31:0] ex_mem_instr;
    reg [4:0] ex_mem_rd;
    reg ex_mem_regwrite, ex_mem_memread, ex_mem_memwrite;
    reg [2:0] ex_mem_funct3;

    wire [1:0] forward_a, forward_b;
    forward_unit u_forward (
        .ex_valid(id_ex_valid),
        .ex_rs1(id_ex_rs1), .ex_rs2(id_ex_rs2),
        .ex_use_rs1(id_ex_use_rs1), .ex_use_rs2(id_ex_use_rs2),
        .ex_mem_valid(ex_mem_valid),
        .ex_mem_regwrite(ex_mem_regwrite && !ex_mem_memread),
        .ex_mem_rd(ex_mem_rd),
        .mem_wb_valid(mem_wb_valid), .mem_wb_regwrite(mem_wb_regwrite),
        .mem_wb_rd(mem_wb_rd), .forward_a(forward_a), .forward_b(forward_b)
    );
    wire [31:0] alu_a_e = (forward_a == 2'b10) ? ex_mem_wb_value :
                          (forward_a == 2'b01) ? mem_wb_data : id_ex_a;
    wire [31:0] forwarded_b_e = (forward_b == 2'b10) ? ex_mem_wb_value :
                                (forward_b == 2'b01) ? mem_wb_data : id_ex_breg;
    wire [31:0] alu_b_e = id_ex_alu_src ? id_ex_imm : forwarded_b_e;
    wire [31:0] alu_result_e;
    wire unused_alu_zero_e;
    alu u_alu (.a(alu_a_e), .b(alu_b_e),
               .alu_op(id_ex_alu_op), .result(alu_result_e), .zero(unused_alu_zero_e));

    wire branch_taken;
    branch_unit u_branch (
        .ex_valid(id_ex_valid), .ex_branch(id_ex_branch),
        .funct3(id_ex_funct3), .src1(alu_a_e),
        .src2(forwarded_b_e), .taken(branch_taken)
    );
    wire [31:0] branch_target;
    wire jump_valid;
    wire [31:0] jump_target, jump_link;
    rv32i_control_target_v73 u_jump (
        .ex_valid(id_ex_valid), .ex_jump(id_ex_jump),
        .ex_jalr(id_ex_jalr), .pc(id_ex_pc),
        .src1(alu_a_e), .imm(id_ex_imm),
        .jump_taken(jump_valid), .branch_target(branch_target),
        .target(jump_target), .link(jump_link)
    );
    wire [31:0] ex_wb_value = id_ex_lui ? id_ex_imm :
                              id_ex_auipc ? branch_target :
                              id_ex_jump ? jump_link : alu_result_e;

    // MEM: LSU has one outstanding request; keep EX/MEM stable until response.
    wire ex_mem_is_mem = ex_mem_valid && (ex_mem_memread || ex_mem_memwrite);
    reg  lsu_req_sent;
    wire lsu_req_valid, lsu_req_ready, lsu_rsp_valid, lsu_rsp_ready;
    wire [31:0] lsu_rsp_rdata, lsu_rsp_tval;
    wire lsu_rsp_err;
    wire [3:0] lsu_rsp_cause;
    assign lsu_req_valid = rst_n && ex_mem_is_mem && !lsu_req_sent;
    assign lsu_rsp_ready = rst_n && ex_mem_is_mem;
    wire lsu_req_fire = lsu_req_valid && lsu_req_ready;
    wire lsu_rsp_fire = lsu_rsp_valid && lsu_rsp_ready;

    rv32i_lsu u_lsu (
        .clk(clk), .rst_n(rst_n),
        .req_valid(lsu_req_valid), .req_ready(lsu_req_ready),
        .req_addr(ex_mem_result), .req_write(ex_mem_memwrite),
        .req_funct3(ex_mem_funct3),
        .req_wdata(ex_mem_store_data), .req_instr(ex_mem_instr),
        .rsp_valid(lsu_rsp_valid), .rsp_ready(lsu_rsp_ready),
        .rsp_rdata(lsu_rsp_rdata), .rsp_err(lsu_rsp_err),
        .rsp_cause(lsu_rsp_cause), .rsp_tval(lsu_rsp_tval),
        .dmem_req_valid(d_req_valid), .dmem_req_ready(d_req_ready),
        .dmem_req_addr(d_req_addr), .dmem_req_write(d_req_write),
        .dmem_req_wdata(d_req_wdata), .dmem_req_wstrb(d_req_wstrb),
        .dmem_rsp_valid(d_rsp_valid), .dmem_rsp_ready(d_rsp_ready),
        .dmem_rsp_rdata(d_rsp_rdata), .dmem_rsp_err(d_rsp_err)
    );

    // One global memory wait freezes younger stages. Prior MEM/WB is cleared
    // during the wait so its register writeback cannot repeat every cycle.
    wire mem_hold = ex_mem_is_mem && !lsu_rsp_fire;
    wire step_pipe = rst_n && !mem_hold;
    // Older faults must beat a younger EX redirect or ID exception.
    wire [31:0] normal_target = jump_valid ? jump_target : branch_target;
    wire [31:0] actual_next_pc = (branch_taken || jump_valid) ? normal_target : jump_link;
    wire mem_fault = lsu_rsp_fire && lsu_rsp_err;
    wire ex_fault = step_pipe && id_ex_valid && (branch_taken || jump_valid) &&
                    (normal_target[1:0] != 2'b00);
    wire trap_pending, capture_fault, trap_enter, sync_trap_enter;
    wire [31:0] trap_pc, trap_cause, trap_tval, trap_vector, mret_pc;
    wire [31:0] sync_trap_pc, sync_trap_cause, sync_trap_tval;
    wire irq_pending;
    wire [31:0] irq_cause;
    reg [31:0] resume_pc_q;
    // Stop issuing new instructions while an enabled IRQ is pending.
    // Let all previously issued instructions finish, including LSU responses.
    // A synchronous exception in the older pipeline wins over an IRQ.
    wire irq_take = rst_n && irq_pending && !trap_pending &&
                    !capture_fault && !sync_trap_enter &&
                    !id_ex_valid && !ex_mem_valid && !mem_wb_valid;
    assign trap_enter = sync_trap_enter || irq_take;
    assign trap_pc = irq_take ? resume_pc_q : sync_trap_pc;
    assign trap_cause = irq_take ? irq_cause : sync_trap_cause;
    assign trap_tval = irq_take ? 32'd0 : sync_trap_tval;

    // Serialize all ID-side architectural state changes and synchronous faults.
    wire serial_wait = id_serial && (id_ex_valid || ex_mem_valid || mem_wb_valid);
    wire id_stall = step_pipe && (load_use_stall || serial_wait || irq_pending);
    // Resolve BOTH directions and target mismatches. A correctly predicted
    // taken branch does not flush. An older fault still suppresses resolution.
    wire ex_complete = step_pipe && id_ex_valid && !capture_fault && !trap_pending;
    wire normal_redirect = ex_complete && (actual_next_pc != id_ex_pred_next);
    assign bp_update_valid = ex_complete && (id_ex_branch || id_ex_jump);
    assign bp_update_pc = id_ex_pc;
    assign bp_update_conditional = id_ex_branch;
    assign bp_update_taken = branch_taken || jump_valid;
    assign bp_update_target = normal_target; // PC+imm even for untaken branch
    assign bp_update_index = id_ex_pred_index;
    assign dbg_bp_resolve = bp_update_valid;
    assign dbg_bp_conditional = bp_update_valid && id_ex_branch;
    assign dbg_bp_actual_taken = bp_update_valid && bp_update_taken;
    assign dbg_bp_pred_taken = id_ex_pred_flags[2];
    assign dbg_bp_pred_direction = id_ex_pred_flags[1];
    assign dbg_bp_hit = id_ex_pred_flags[0];
    assign dbg_bp_miss = bp_update_valid && (actual_next_pc != id_ex_pred_next);
    assign dbg_bp_pc = id_ex_pc;
    assign dbg_bp_pred_next_pc = id_ex_pred_next;
    assign dbg_bp_actual_next_pc = actual_next_pc;
    wire id_issue = step_pipe && !normal_redirect && !capture_fault &&
                    !trap_pending && !id_stall && id_serial;
    wire id_fault_fire = id_issue && id_fault_d;
    wire mret_fire = id_issue && is_mret_d && !id_fault_d;
    wire fence_fire = id_issue && is_fence_d && !id_fault_d;
    wire [31:0] id_cause = fetch_misaligned_d ? 32'd0 :
                          if_id_error ? 32'd1 :
                          is_ecall_d ? 32'd11 :
                          is_ebreak_d ? 32'd3 : 32'd2;
    wire [31:0] id_tval = (fetch_misaligned_d || if_id_error || is_ebreak_d) ?
                         if_id_pc : is_ecall_d ? 32'd0 : if_id_instr;

    rv32i_trap_ctrl u_trap_ctrl (
        .clk(clk), .rst_n(rst_n), .older_wb_valid(mem_wb_valid),
        .mem_fault(mem_fault), .mem_pc(ex_mem_pc),
        .mem_cause({28'd0,lsu_rsp_cause}), .mem_tval(lsu_rsp_tval),
        .ex_fault(ex_fault), .ex_pc(id_ex_pc), .ex_tval(normal_target),
        .id_fault(id_fault_fire), .id_pc(if_id_pc), .id_cause(id_cause),
        .id_tval(id_tval), .pending(trap_pending), .capture(capture_fault),
        .trap_enter(sync_trap_enter), .trap_pc(sync_trap_pc),
        .trap_cause(sync_trap_cause), .trap_tval(sync_trap_tval)
    );

    assign redirect = trap_enter || mret_fire || normal_redirect;
    assign redirect_target = trap_enter ? trap_vector :
                             mret_fire ? mret_pc : actual_next_pc;
    assign fetch_ready = step_pipe && !id_stall && !redirect &&
                         !capture_fault && !trap_pending;

    // The faulting EX/MEM or EX instruction is killed, but MEM/WB of an
    // older successful instruction is still allowed to finish.
    wire decode_fire = step_pipe && !redirect && !id_stall &&
                       !capture_fault && !trap_pending && !id_serial &&
                       if_id_valid && supported_d;
    assign csr_issue = id_issue && is_csr_d && !id_fault_d;
    assign csr_legal_commit = csr_issue && !csr_illegal;
    wire serial_retire = csr_legal_commit || mret_fire || fence_fire;
    wire retire_valid = (rst_n && mem_wb_valid) || serial_retire;
    rv32i_csr u_csr (
        .clk(clk), .rst_n(rst_n),
        .csr_valid(rst_n && if_id_valid && is_csr_d),
        .csr_commit(csr_issue),
        .csr_addr(if_id_instr[31:20]),
        .csr_funct3(if_id_instr[14:12]),
        .csr_src_field(if_id_instr[19:15]),
        .csr_rs1_value(rs1_data_d),
        .csr_rdata(csr_rdata), .csr_illegal(csr_illegal),
        .trap_enter(trap_enter), .trap_pc(trap_pc), .trap_cause(trap_cause),
        .trap_tval(trap_tval), .trap_vector(trap_vector),
        .mret_valid(mret_fire), .mret_pc(mret_pc),
        .irq_software(irq_software), .irq_timer(irq_timer), .irq_external(irq_external),
        .irq_pending(irq_pending), .irq_cause(irq_cause),
        .retire_valid(retire_valid)
    );

    // This is an issue-frontier PC, not a speculative fetch request address.
    // At IRQ entry the older pipeline is empty, so it is exactly the PC
    // of the next instruction that must execute after MRET.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            resume_pc_q <= RESET_PC;
        else if (redirect)
            resume_pc_q <= redirect_target;
        else if (decode_fire || serial_retire)
            resume_pc_q <= if_id_pc + 32'd4;
        else if (ex_complete)
            // Correct taken prediction needs no redirect, but IRQ must still
            // resume at the architectural target when older stages drain.
            resume_pc_q <= actual_next_pc;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            if_id_valid <= 1'b0;
            if_id_pc <= 32'd0;
            if_id_instr <= NOP;
            if_id_error <= 1'b0;
            if_id_pred_next <= 0; if_id_pred_index <= 0; if_id_pred_flags <= 0;
            id_ex_pred_next <= 0; id_ex_pred_index <= 0; id_ex_pred_flags <= 0;
            id_ex_valid <= 1'b0;
            id_ex_pc <= 32'd0;
            id_ex_a <= 32'd0;
            id_ex_breg <= 32'd0;
            id_ex_imm <= 32'd0;
            id_ex_alu_op <= 4'd0;
            id_ex_alu_src <= 1'b0;
            id_ex_regwrite <= 1'b0;
            id_ex_memread <= 1'b0;
            id_ex_memwrite <= 1'b0;
            id_ex_rd <= 5'd0;
            id_ex_rs1 <= 5'd0;
            id_ex_rs2 <= 5'd0;
            id_ex_use_rs1 <= 1'b0;
            id_ex_use_rs2 <= 1'b0;
            id_ex_branch <= 1'b0;
            id_ex_jump <= 1'b0;
            id_ex_jalr <= 1'b0;
            id_ex_lui <= 1'b0;
            id_ex_auipc <= 1'b0;
            id_ex_funct3 <= 3'd0;
            id_ex_instr <= NOP;
            ex_mem_valid <= 1'b0;
            ex_mem_pc <= 32'd0;
            ex_mem_result <= 32'd0;
            ex_mem_store_data <= 32'd0;
            ex_mem_wb_value <= 32'd0;
            ex_mem_rd <= 5'd0;
            ex_mem_regwrite <= 1'b0;
            ex_mem_memread <= 1'b0;
            ex_mem_memwrite <= 1'b0;
            ex_mem_funct3 <= 3'd0;
            ex_mem_instr <= NOP;
            mem_wb_valid <= 1'b0;
            mem_wb_pc <= 32'd0;
            mem_wb_data <= 32'd0;
            mem_wb_instr <= NOP;
            mem_wb_rd <= 5'd0;
            mem_wb_regwrite <= 1'b0;
            lsu_req_sent <= 1'b0;
        end else begin
            // Track a single request for the current EX/MEM memory operation.
            if (lsu_req_fire)
                lsu_req_sent <= 1'b1;
            if (step_pipe)
                lsu_req_sent <= 1'b0;

            if (step_pipe) begin
                // IF/ID: misprediction redirect discards wrong path, load-use holds it.
                if (redirect || capture_fault || trap_pending) begin
                    if_id_valid <= 1'b0;
                    if_id_error <= 1'b0;
                    if_id_instr <= NOP;
                end else if (!id_stall) begin
                    if_id_valid <= fetch_valid;
                    if_id_pc <= fetch_pc;
                    if_id_instr <= fetch_instr;
                    if_id_error <= fetch_error;
                    if_id_pred_next <= fetch_pred_next;
                    if_id_pred_index <= fetch_pred_index;
                    if_id_pred_flags <= {fetch_pred_taken,fetch_pred_direction,fetch_pred_hit};
                end

                // ID/EX: bubble for load-use hazard or EX redirect.
                id_ex_valid <= decode_fire;
                id_ex_pc <= if_id_pc;
                id_ex_a <= src1_d;
                id_ex_breg <= src2_d;
                id_ex_imm <= imm_d;
                id_ex_alu_op <= dec_alu_op;
                id_ex_alu_src <= dec_alu_src;
                id_ex_regwrite <= decode_fire && dec_regwrite;
                id_ex_memread <= decode_fire && dec_memread;
                id_ex_memwrite <= decode_fire && dec_memwrite;
                id_ex_rd <= dec_rd;
                id_ex_rs1 <= dec_rs1;
                id_ex_rs2 <= dec_rs2;
                id_ex_use_rs1 <= decode_fire && use_rs1_d;
                id_ex_use_rs2 <= decode_fire && use_rs2_d;
                id_ex_branch <= decode_fire && is_branch_d;
                id_ex_jump <= decode_fire && (is_jal_d || is_jalr_d);
                id_ex_jalr <= decode_fire && is_jalr_d;
                id_ex_lui <= decode_fire && is_lui_d;
                id_ex_auipc <= decode_fire && is_auipc_d;
                id_ex_funct3 <= if_id_instr[14:12];
                id_ex_instr <= if_id_instr;
                id_ex_pred_next <= if_id_pred_next;
                id_ex_pred_index <= if_id_pred_index;
                id_ex_pred_flags <= if_id_pred_flags;

                // EX/MEM: memory requests cannot leave until LSU response.
                ex_mem_valid <= id_ex_valid && !capture_fault && !trap_pending;
                ex_mem_pc <= id_ex_pc;
                ex_mem_result <= alu_result_e;
                ex_mem_wb_value <= ex_wb_value;
                ex_mem_store_data <= forwarded_b_e;
                ex_mem_rd <= id_ex_rd;
                ex_mem_regwrite <= id_ex_regwrite && !capture_fault && !trap_pending;
                ex_mem_memread <= id_ex_memread && !capture_fault && !trap_pending;
                ex_mem_memwrite <= id_ex_memwrite && !capture_fault && !trap_pending;
                ex_mem_funct3 <= id_ex_funct3;
                ex_mem_instr <= id_ex_instr;

                // MEM/WB: memory loads retire only with accepted LSU response.
                mem_wb_valid <= ex_mem_valid &&
                        (!ex_mem_is_mem || (lsu_rsp_fire && !lsu_rsp_err));
                mem_wb_instr <= ex_mem_instr;
                mem_wb_pc <= ex_mem_pc;
                mem_wb_data <= ex_mem_memread ? lsu_rsp_rdata : ex_mem_wb_value;
                mem_wb_rd <= ex_mem_rd;
                mem_wb_regwrite <= ex_mem_regwrite &&
                        (!ex_mem_is_mem || !lsu_rsp_err);
            end else begin
                // Older instruction may WB once, then clear during a memory wait.
                mem_wb_valid <= 1'b0;
                mem_wb_regwrite <= 1'b0;
            end
        end
    end

    assign dbg_wb_we = wb_we;
    assign dbg_wb_pc = csr_legal_commit ? if_id_pc : mem_wb_pc;
    assign dbg_wb_rd = wb_rd;
    assign dbg_wb_data = wb_data;
    assign dbg_csr_valid = csr_legal_commit;
    assign dbg_csr_illegal = id_fault_fire && is_csr_d && csr_illegal;
    assign dbg_csr_pc = if_id_pc;
    assign dbg_csr_addr = if_id_instr[31:20];
    assign dbg_csr_rdata = csr_rdata;
    assign dbg_retire_valid = retire_valid;
    assign dbg_retire_pc = serial_retire ? if_id_pc : mem_wb_pc;
    assign dbg_retire_instr = serial_retire ? if_id_instr : mem_wb_instr;
    assign dbg_trap_valid = trap_enter;
    assign dbg_trap_pc = trap_pc;
    assign dbg_trap_cause = trap_cause;
    assign dbg_trap_tval = trap_tval;
    assign dbg_trap_target = trap_vector;
    assign dbg_mret_valid = mret_fire;
    assign dbg_mret_pc = mret_pc;
    assign dbg_irq_take = irq_take;
    assign dbg_irq_pending = irq_pending;
    assign dbg_resume_pc = resume_pc_q;
    // Store completion only (not the initial request to the LSU).
    assign dbg_store_valid = lsu_rsp_fire && ex_mem_memwrite && !lsu_rsp_err;
    assign dbg_store_pc = ex_mem_pc;
    assign dbg_store_addr = ex_mem_result;
    assign dbg_store_wdata = ex_mem_store_data;
    assign dbg_store_wstrb = ex_mem_funct3 == 3'b010 ? 4'b1111 :
                            ex_mem_funct3 == 3'b001 ?
                                (4'b0011 << ex_mem_result[1:0]) :
                                (4'b0001 << ex_mem_result[1:0]);
    assign dbg_store_funct3 = ex_mem_funct3;
    assign dbg_branch_valid = step_pipe && id_ex_valid && id_ex_branch && !capture_fault && !trap_pending;
    assign dbg_branch_taken = branch_taken;
    assign dbg_branch_pc = id_ex_pc;
    assign dbg_jump_valid = step_pipe && jump_valid && !capture_fault && !trap_pending;
    assign dbg_jump_pc = id_ex_pc;
    assign dbg_jump_target = jump_target;
    assign dbg_jump_link = jump_link;
    // Diagnostics are now accompanied by precise synchronous trap entry.
    assign dbg_fetch_fault = id_fault_fire && if_id_error;
    assign dbg_lsu_fault = lsu_rsp_fire && lsu_rsp_err;
    assign dbg_lsu_cause = lsu_rsp_cause;
    assign dbg_lsu_tval = lsu_rsp_tval;
    // Optional passive instrumentation. No trace signal feeds pipeline control.
    generate if (TRACE_ENABLE != 0) begin : g_trace
        reg [63:0] order_q;
        reg handler_pending_q;
        // Forwarded operand values at EX, not the stale ID register read.
        wire [4:0] e_rs1 = id_ex_use_rs1 ? id_ex_rs1 : 5'd0;
        wire [4:0] e_rs2 = id_ex_use_rs2 ? id_ex_rs2 : 5'd0;
        wire [31:0] e_rs1_data = (e_rs1 != 0) ? alu_a_e : 32'd0;
        wire [31:0] e_rs2_data = (e_rs2 != 0) ? forwarded_b_e : 32'd0;
        wire [31:0] e_next_pc = actual_next_pc;
        reg [4:0] m_rs1, m_rs2, w_rs1, w_rs2;
        reg [31:0] m_rs1_data, m_rs2_data, m_next_pc;
        reg [31:0] w_rs1_data, w_rs2_data, w_next_pc;

        // Record actual bus transaction metadata. LSU holds one outstanding
        // operation, so it is paired with EX/MEM until LSU response.
        reg [31:0] bus_addr_q, bus_wdata_q, bus_rdata_q;
        reg [3:0] bus_wmask_q;
        reg [31:0] w_mem_addr, w_mem_rdata, w_mem_wdata;
        reg [3:0] w_mem_rmask, w_mem_wmask;
        wire [3:0] load_mask = (ex_mem_funct3 == 3'b000 ||
                                  ex_mem_funct3 == 3'b100) ?
                                  (4'b0001 << ex_mem_result[1:0]) :
                               (ex_mem_funct3 == 3'b001 ||
                                  ex_mem_funct3 == 3'b101) ?
                                  (4'b0011 << ex_mem_result[1:0]) : 4'b1111;
        function [31:0] byte_mask;
            input [3:0] mask;
            begin
                byte_mask = {{8{mask[3]}},{8{mask[2]}},
                             {8{mask[1]}},{8{mask[0]}}};
            end
        endfunction

        // Capture metadata from the oldest synchronous fault at its
        // detection edge, before the pipeline registers are flushed.
        reg [31:0] fault_insn_q, fault_rs1_data_q, fault_rs2_data_q;
        reg [4:0] fault_rs1_q, fault_rs2_q;
        wire [4:0] serial_rs1 = (is_csr_d && !if_id_instr[14]) ?
                                if_id_instr[19:15] : 5'd0;
        wire [31:0] serial_rs1_data = (serial_rs1 != 0) ? rs1_data_d : 32'd0;
        wire [31:0] id_trap_insn = (if_id_error || fetch_misaligned_d) ?
                                   32'd0 : if_id_instr;
        always @(posedge clk or negedge rst_n) begin
            if (!rst_n) begin
                order_q <= 64'd0;
                handler_pending_q <= 1'b0;
                m_rs1 <= 0; m_rs2 <= 0; w_rs1 <= 0; w_rs2 <= 0;
                m_rs1_data <= 0; m_rs2_data <= 0; m_next_pc <= 0;
                w_rs1_data <= 0; w_rs2_data <= 0; w_next_pc <= 0;
                bus_addr_q <= 0; bus_wdata_q <= 0; bus_rdata_q <= 0; bus_wmask_q <= 0;
                w_mem_addr <= 0; w_mem_rdata <= 0; w_mem_wdata <= 0;
                w_mem_rmask <= 0; w_mem_wmask <= 0;
                fault_insn_q <= 0; fault_rs1_q <= 0; fault_rs2_q <= 0;
                fault_rs1_data_q <= 0; fault_rs2_data_q <= 0;
            end else begin
                if (rvfi_valid) order_q <= order_q + 64'd1;
                // Both async and sync trap entry mark the first handler
                // instruction, not the faulting instruction itself.
                if (trap_enter) handler_pending_q <= 1'b1;
                else if (rvfi_valid) handler_pending_q <= 1'b0;
                if (d_req_valid && d_req_ready) begin
                    bus_addr_q <= d_req_addr;
                    bus_wmask_q <= d_req_wstrb;
                    bus_wdata_q <= d_req_wdata;
                end
                if (d_rsp_valid && d_rsp_ready)
                    bus_rdata_q <= d_rsp_rdata;
                if (step_pipe) begin
                    m_rs1 <= e_rs1; m_rs2 <= e_rs2;
                    m_rs1_data <= e_rs1_data; m_rs2_data <= e_rs2_data;
                    m_next_pc <= e_next_pc;
                    w_rs1 <= m_rs1; w_rs2 <= m_rs2;
                    w_rs1_data <= m_rs1_data; w_rs2_data <= m_rs2_data;
                    w_next_pc <= m_next_pc;
                    // No valid memory event on a fault or non-memory instruction.
                    w_mem_addr <= ex_mem_is_mem && !lsu_rsp_err ? bus_addr_q : 32'd0;
                    w_mem_rmask <= ex_mem_is_mem && ex_mem_memread && !lsu_rsp_err ?
                                   load_mask : 4'd0;
                    w_mem_wmask <= ex_mem_is_mem && ex_mem_memwrite && !lsu_rsp_err ?
                                   bus_wmask_q : 4'd0;
                    w_mem_rdata <= ex_mem_is_mem && ex_mem_memread && !lsu_rsp_err ?
                                   bus_rdata_q & byte_mask(load_mask) : 32'd0;
                    w_mem_wdata <= ex_mem_is_mem && ex_mem_memwrite && !lsu_rsp_err ?
                                   bus_wdata_q & byte_mask(bus_wmask_q) : 32'd0;
                end
                if (capture_fault) begin
                    fault_insn_q <= mem_fault ? ex_mem_instr : id_ex_instr;
                    fault_rs1_q <= mem_fault ? m_rs1 : e_rs1;
                    fault_rs2_q <= mem_fault ? m_rs2 : e_rs2;
                    fault_rs1_data_q <= mem_fault ? m_rs1_data : e_rs1_data;
                    fault_rs2_data_q <= mem_fault ? m_rs2_data : e_rs2_data;
                end
            end
        end
        // Async interrupt entry is a separate debug event, not an instruction.
        // Synchronous faults consume an RVFI order slot but NOT a minstret slot.
        assign rvfi_valid = retire_valid || sync_trap_enter;
        assign rvfi_order = order_q;
        assign rvfi_trap = sync_trap_enter;
        assign rvfi_halt = 1'b0;
        assign rvfi_intr = rvfi_valid && handler_pending_q;
        assign rvfi_mode = 2'b11;
        assign rvfi_ixl = 2'b01;
        assign rvfi_insn = sync_trap_enter ?
                           (trap_pending ? fault_insn_q : id_trap_insn) :
                           serial_retire ? if_id_instr : mem_wb_instr;
        assign rvfi_pc_rdata = sync_trap_enter ? trap_pc :
                               serial_retire ? if_id_pc : mem_wb_pc;
        assign rvfi_pc_wdata = sync_trap_enter ? trap_vector :
                               mret_fire ? mret_pc :
                               serial_retire ? if_id_pc + 32'd4 : w_next_pc;
        assign rvfi_rs1_addr = sync_trap_enter ?
                               (trap_pending ? fault_rs1_q : serial_rs1) :
                               serial_retire ? serial_rs1 : w_rs1;
        assign rvfi_rs2_addr = sync_trap_enter ?
                               (trap_pending ? fault_rs2_q : 5'd0) :
                               serial_retire ? 5'd0 : w_rs2;
        assign rvfi_rs1_rdata = sync_trap_enter ?
                                (trap_pending ? fault_rs1_data_q : serial_rs1_data) :
                                serial_retire ? serial_rs1_data : w_rs1_data;
        assign rvfi_rs2_rdata = sync_trap_enter ?
                                (trap_pending ? fault_rs2_data_q : 32'd0) :
                                serial_retire ? 32'd0 : w_rs2_data;
        assign rvfi_rd_addr = (rvfi_valid && !rvfi_trap && wb_we) ? wb_rd : 5'd0;
        assign rvfi_rd_wdata = (rvfi_valid && !rvfi_trap && wb_we) ? wb_data : 32'd0;
        wire normal_mem_trace = rvfi_valid && !rvfi_trap && !serial_retire;
        assign rvfi_mem_addr = normal_mem_trace ? w_mem_addr : 32'd0;
        assign rvfi_mem_rmask = normal_mem_trace ? w_mem_rmask : 4'd0;
        assign rvfi_mem_wmask = normal_mem_trace ? w_mem_wmask : 4'd0;
        assign rvfi_mem_rdata = normal_mem_trace ? w_mem_rdata : 32'd0;
        assign rvfi_mem_wdata = normal_mem_trace ? w_mem_wdata : 32'd0;
    end else begin : g_no_trace
        assign rvfi_valid = 1'd0;
        assign rvfi_order = 64'd0;
        assign rvfi_insn = 32'd0;
        assign rvfi_trap = 1'd0;
        assign rvfi_halt = 1'd0;
        assign rvfi_intr = 1'd0;
        assign rvfi_mode = 2'd0;
        assign rvfi_ixl = 2'd0;
        assign rvfi_rs1_addr = 5'd0;
        assign rvfi_rs2_addr = 5'd0;
        assign rvfi_rs1_rdata = 32'd0;
        assign rvfi_rs2_rdata = 32'd0;
        assign rvfi_rd_addr = 5'd0;
        assign rvfi_rd_wdata = 32'd0;
        assign rvfi_pc_rdata = 32'd0;
        assign rvfi_pc_wdata = 32'd0;
        assign rvfi_mem_addr = 32'd0;
        assign rvfi_mem_rmask = 4'd0;
        assign rvfi_mem_wmask = 4'd0;
        assign rvfi_mem_rdata = 32'd0;
        assign rvfi_mem_wdata = 32'd0;
    end endgenerate
endmodule
