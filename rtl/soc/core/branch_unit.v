`timescale 1ns / 1ps
// RV32I branch comparison in EX using *forwarded* source operands.
// BEQ, BNE, BLT, BGE, BLTU, BGEU are supported.
module branch_unit (
    input  wire        ex_valid,
    input  wire        ex_branch,
    input  wire [2:0]  funct3,
    input  wire [31:0] src1,
    input  wire [31:0] src2,
    output reg         taken
);
    always @(*) begin
        taken = 1'b0;
        if (ex_valid && ex_branch) begin
            case (funct3)
                3'b000: taken = (src1 == src2);                   // BEQ
                3'b001: taken = (src1 != src2);                   // BNE
                3'b100: taken = ($signed(src1) < $signed(src2));  // BLT
                3'b101: taken = ($signed(src1) >= $signed(src2)); // BGE
                3'b110: taken = (src1 < src2);                   // BLTU
                3'b111: taken = (src1 >= src2);                  // BGEU
                default: taken = 1'b0;
            endcase
        end
    end
endmodule
