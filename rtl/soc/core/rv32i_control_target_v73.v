`timescale 1ns/1ps
// Common CPU branch/jump target logic, independent of BPU mode.
module rv32i_control_target_v73 (
    input wire ex_valid, ex_jump, ex_jalr,
    input wire [31:0] pc, src1, imm,
    output wire jump_taken,
    output wire [31:0] branch_target, target, link
);
    wire [31:1] jalr_hi;
    wire unused_jalr_lsb;
    rv32i_target_add32_v73 u_pc_imm (.a(pc), .b(imm), .sum(branch_target));
    rv32i_target_add32_v73 u_rs1_imm (.a(src1), .b(imm), .sum({jalr_hi, unused_jalr_lsb}));
    assign jump_taken = ex_valid && ex_jump;
    assign target = ex_jalr ? {jalr_hi, 1'b0} : branch_target;
    assign link = pc + 32'd4;
endmodule
