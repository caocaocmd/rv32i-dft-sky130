`timescale 1ns / 1ps
// Lesson 12 decoder: ALU reg/reg, ALU immediate, LUI/AUIPC,
// LB/LH/LW/LBU/LHU and SB/SH/SW, all 6 branches, JAL/JALR.
// "lui" and "auipc" output flags are added to the Lesson 11 interface.
module decoder (
    input  wire [31:0] instr,
    output wire [4:0] rs1_addr,
    output wire [4:0] rs2_addr,
    output wire [4:0] rd_addr,
    output reg [3:0]  alu_op,
    output reg [2:0]  imm_sel,
    output reg        alu_src,
    output reg        reg_write,
    output reg        mem_read,
    output reg        mem_write,
    output reg        branch,
    output reg        jump,
    output reg        jalr,
    output reg        lui,
    output reg        auipc,
    output reg        illegal_instr
);
wire [6:0] opcode = instr[6:0];
wire [2:0] funct3 = instr[14:12];
wire [6:0] funct7 = instr[31:25];
assign rd_addr = instr[11:7];
assign rs1_addr = instr[19:15];
assign rs2_addr = instr[24:20];
localparam ALU_ADD=4'd0, ALU_SUB=4'd1, ALU_AND=4'd2,
           ALU_OR=4'd3, ALU_XOR=4'd4, ALU_SLL=4'd5,
           ALU_SRL=4'd6, ALU_SRA=4'd7, ALU_SLT=4'd8,
           ALU_SLTU=4'd9;
localparam IMM_I=3'd0, IMM_S=3'd1, IMM_B=3'd2,
           IMM_U=3'd3, IMM_J=3'd4;
always @(*) begin
    alu_op=ALU_ADD;
    imm_sel=IMM_I;
    alu_src=1'b0;
    reg_write=1'b0;
    mem_read=1'b0;
    mem_write=1'b0;
    branch=1'b0;
    jump=1'b0;
    jalr=1'b0;
    lui=1'b0;
    auipc=1'b0;
    illegal_instr=1'b1;
    case (opcode)
        7'b0110011: begin // OP register-register
            if (funct7 == 7'b0000000) begin
                case (funct3)
                    3'b000: begin alu_op=ALU_ADD;  illegal_instr=1'b0; end
                    3'b001: begin alu_op=ALU_SLL;  illegal_instr=1'b0; end
                    3'b010: begin alu_op=ALU_SLT;  illegal_instr=1'b0; end
                    3'b011: begin alu_op=ALU_SLTU; illegal_instr=1'b0; end
                    3'b100: begin alu_op=ALU_XOR;  illegal_instr=1'b0; end
                    3'b101: begin alu_op=ALU_SRL;  illegal_instr=1'b0; end
                    3'b110: begin alu_op=ALU_OR;   illegal_instr=1'b0; end
                    3'b111: begin alu_op=ALU_AND;  illegal_instr=1'b0; end
                    default: ;
                endcase
            end else if (funct7 == 7'b0100000) begin
                case (funct3)
                    3'b000: begin alu_op=ALU_SUB; illegal_instr=1'b0; end
                    3'b101: begin alu_op=ALU_SRA; illegal_instr=1'b0; end
                    default: ;
                endcase
            end
            if (!illegal_instr) reg_write=1'b1;
        end
        7'b0010011: begin // OP-IMM
            imm_sel=IMM_I;
            alu_src=1'b1;
            case (funct3)
                3'b000: begin alu_op=ALU_ADD;  illegal_instr=1'b0; end // ADDI
                3'b010: begin alu_op=ALU_SLT;  illegal_instr=1'b0; end // SLTI
                3'b011: begin alu_op=ALU_SLTU; illegal_instr=1'b0; end // SLTIU
                3'b100: begin alu_op=ALU_XOR;  illegal_instr=1'b0; end // XORI
                3'b110: begin alu_op=ALU_OR;   illegal_instr=1'b0; end // ORI
                3'b111: begin alu_op=ALU_AND;  illegal_instr=1'b0; end // ANDI
                3'b001: begin // SLLI: upper 7 bits must be zero in RV32I
                    if (funct7 == 7'b0000000) begin
                        alu_op=ALU_SLL;
                        illegal_instr=1'b0;
                    end
                end
                3'b101: begin // SRLI/SRAI: bit30 (and the rest of funct7) matters
                    if (funct7 == 7'b0000000) begin
                        alu_op=ALU_SRL;
                        illegal_instr=1'b0;
                    end else if (funct7 == 7'b0100000) begin
                        alu_op=ALU_SRA;
                        illegal_instr=1'b0;
                    end
                end
                default: ;
            endcase
            if (!illegal_instr) reg_write=1'b1;
        end
        7'b0110111: begin // LUI
            imm_sel=IMM_U;
            lui=1'b1;
            reg_write=1'b1;
            illegal_instr=1'b0;
        end
        7'b0010111: begin // AUIPC
            imm_sel=IMM_U;
            auipc=1'b1;
            reg_write=1'b1;
            illegal_instr=1'b0;
        end
        7'b0000011: begin // LB/LH/LW/LBU/LHU
            case (funct3)
                3'b000,3'b001,3'b010,3'b100,3'b101: begin
                    imm_sel=IMM_I;
                    alu_src=1'b1;
                    mem_read=1'b1;
                    reg_write=1'b1;
                    illegal_instr=1'b0;
                end
                default: ;
            endcase
        end
        7'b0100011: begin // SB/SH/SW
            case (funct3)
                3'b000,3'b001,3'b010: begin
                    imm_sel=IMM_S;
                    alu_src=1'b1;
                    mem_write=1'b1;
                    illegal_instr=1'b0;
                end
                default: ;
            endcase
        end
        7'b1100011: begin // BEQ/BNE/BLT/BGE/BLTU/BGEU
            case (funct3)
                3'b000,3'b001,3'b100,3'b101,3'b110,3'b111: begin
                    imm_sel=IMM_B;
                    branch=1'b1;
                    alu_op=ALU_SUB;
                    illegal_instr=1'b0;
                end
                default: ;
            endcase
        end
        7'b1101111: begin // JAL
            imm_sel=IMM_J;
            jump=1'b1;
            reg_write=1'b1;
            illegal_instr=1'b0;
        end
        7'b1100111: begin // JALR
            if (funct3 == 3'b000) begin
                imm_sel=IMM_I;
                alu_src=1'b1;
                jump=1'b1;
                jalr=1'b1;
                reg_write=1'b1;
                illegal_instr=1'b0;
            end
        end
        default: ;
    endcase
end
endmodule
