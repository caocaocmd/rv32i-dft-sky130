`timescale 1ns / 1ps
// Lesson 18: ALU operand forwarding for a 5-stage pipeline.
// 00: ID/EX latched register operand
// 10: EX/MEM result (higher priority: newer producer)
// 01: MEM/WB result (older producer)
module forward_unit (
    input  wire        ex_valid,
    input  wire [4:0]  ex_rs1,
    input  wire [4:0]  ex_rs2,
    input  wire        ex_use_rs1,
    input  wire        ex_use_rs2,
    input  wire        ex_mem_valid,
    input  wire        ex_mem_regwrite,
    input  wire [4:0]  ex_mem_rd,
    input  wire        mem_wb_valid,
    input  wire        mem_wb_regwrite,
    input  wire [4:0]  mem_wb_rd,
    output reg  [1:0]  forward_a,
    output reg  [1:0]  forward_b
);
    always @(*) begin
        forward_a = 2'b00;
        forward_b = 2'b00;

        if (ex_valid) begin
            if (ex_use_rs1 && (ex_rs1 != 5'd0)) begin
                if (ex_mem_valid && ex_mem_regwrite &&
                    (ex_mem_rd != 5'd0) && (ex_mem_rd == ex_rs1))
                    forward_a = 2'b10;
                else if (mem_wb_valid && mem_wb_regwrite &&
                         (mem_wb_rd != 5'd0) && (mem_wb_rd == ex_rs1))
                    forward_a = 2'b01;
            end

            if (ex_use_rs2 && (ex_rs2 != 5'd0)) begin
                if (ex_mem_valid && ex_mem_regwrite &&
                    (ex_mem_rd != 5'd0) && (ex_mem_rd == ex_rs2))
                    forward_b = 2'b10;
                else if (mem_wb_valid && mem_wb_regwrite &&
                         (mem_wb_rd != 5'd0) && (mem_wb_rd == ex_rs2))
                    forward_b = 2'b01;
            end
        end
    end
endmodule
