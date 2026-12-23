`timescale 1ns/1ps
// Precise synchronous trap arbitration for the in-order RV32I pipeline.
// MEM fault wins over EX fault; either kills all younger instructions.
// Save the fault before forwarding state changes and wait for older WB.
// ID faults are presented only after the older pipeline is empty.
// Interrupts are intentionally NOT included in this stage.
module rv32i_trap_ctrl (
    input wire clk, rst_n,
    input wire older_wb_valid,
    input wire mem_fault,
    input wire [31:0] mem_pc, mem_cause, mem_tval,
    input wire ex_fault,
    input wire [31:0] ex_pc, ex_tval,
    input wire id_fault,
    input wire [31:0] id_pc, id_cause, id_tval,
    output reg pending,
    output wire capture,
    output wire trap_enter,
    output wire [31:0] trap_pc, trap_cause, trap_tval
);
    reg [31:0] pc_q, cause_q, tval_q;
    assign capture = rst_n && !pending && (mem_fault || ex_fault);
    assign trap_enter = rst_n &&
        ((pending && !older_wb_valid) || (!pending && !capture && id_fault));
    assign trap_pc    = pending ? pc_q    : id_pc;
    assign trap_cause = pending ? cause_q : id_cause;
    assign trap_tval  = pending ? tval_q  : id_tval;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pending <= 1'b0;
            pc_q <= 32'd0;
            cause_q <= 32'd0;
            tval_q <= 32'd0;
        end else if (capture) begin
            pending <= 1'b1;
            pc_q <= mem_fault ? mem_pc : ex_pc;
            cause_q <= mem_fault ? mem_cause : 32'd0; // taken target misaligned
            tval_q <= mem_fault ? mem_tval : ex_tval;
        end else if (pending && trap_enter) begin
            pending <= 1'b0;
        end
    end
endmodule
