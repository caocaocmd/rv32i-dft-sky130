`timescale 1ns / 1ps
// RV32I 10-operation combinational ALU. Operands are bit vectors;
// signed interpretation only for SLT/SRA. Internal op codes are NOT ISA opcode.
module alu (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [3:0]  alu_op,
    output reg  [31:0] result,
    output wire        zero
);
localparam ALU_ADD=4'd0, ALU_SUB=4'd1, ALU_AND=4'd2,
           ALU_OR=4'd3, ALU_XOR=4'd4, ALU_SLL=4'd5,
           ALU_SRL=4'd6, ALU_SRA=4'd7, ALU_SLT=4'd8,
           ALU_SLTU=4'd9;
always @(*) begin
    case (alu_op)
        ALU_ADD:  result = a + b;
        ALU_SUB:  result = a - b;
        ALU_AND:  result = a & b;
        ALU_OR:   result = a | b;
        ALU_XOR:  result = a ^ b;
        ALU_SLL:  result = a << b[4:0];
        ALU_SRL:  result = a >> b[4:0];
        ALU_SRA:  result = $signed(a) >>> b[4:0];
        ALU_SLT:  result = ($signed(a) < $signed(b)) ? 32'd1 : 32'd0;
        ALU_SLTU: result = (a < b) ? 32'd1 : 32'd0;
        default:  result = 32'd0;
    endcase
end
assign zero = (result == 32'd0);
endmodule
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
`timescale 1ns / 1ps
// Lesson 19: one-cycle load-use hazard detection.
// When IF/ID actually uses the destination of the load now in ID/EX,
// freeze PC + IF/ID and inject a bubble into ID/EX.
module hazard_unit (
    input  wire       id_valid,
    input  wire [4:0] id_rs1,
    input  wire [4:0] id_rs2,
    input  wire       id_use_rs1,
    input  wire       id_use_rs2,
    input  wire       ex_valid,
    input  wire       ex_memread,
    input  wire [4:0] ex_rd,
    output wire       stall
);
    wire dependency_a;
    wire dependency_b;

    assign dependency_a = id_use_rs1 && (id_rs1 == ex_rd);
    assign dependency_b = id_use_rs2 && (id_rs2 == ex_rd);
    assign stall = id_valid && ex_valid && ex_memread &&
                   (ex_rd != 5'd0) &&
                   (dependency_a || dependency_b);
endmodule
`timescale 1ns / 1ps
// Immediate selector: 000=I, 001=S, 010=B, 011=U, 100=J.
module imm_gen (
    input wire [31:0] instr,
    input wire [2:0] imm_sel,
    output reg [31:0] imm
);
always @(*) begin
    case (imm_sel)
        3'b000: imm = {{20{instr[31]}}, instr[31:20]};
        3'b001: imm = {{20{instr[31]}}, instr[31:25], instr[11:7]};
        3'b010: imm = {{19{instr[31]}}, instr[31], instr[7],
                       instr[30:25], instr[11:8], 1'b0};
        3'b011: imm = {instr[31:12], 12'b0};
        3'b100: imm = {{11{instr[31]}}, instr[31], instr[19:12],
                       instr[20], instr[30:21], 1'b0};
        default: imm = 32'd0;
    endcase
end
    // Opcode is handled by decoder.
    wire unused_opcode = &{1'b0, instr[6:0]};

endmodule
`timescale 1ns / 1ps
// Teaching 2-read 1-write register file. x0 is hardwired to zero.
module regfile (
    input wire clk,
    input wire rst_n,
    input wire we,
    input wire [4:0] waddr,
    input wire [31:0] wdata,
    input wire [4:0] raddr1,
    input wire [4:0] raddr2,
    output wire [31:0] rdata1,
    output wire [31:0] rdata2
);
reg [31:0] regs [0:31];
integer i;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        for (i=0; i<32; i=i+1)
            regs[i] <= 32'd0;
    end else if (we && waddr != 5'd0) begin
        regs[waddr] <= wdata;
    end
end
assign rdata1 = raddr1 == 5'd0 ? 32'd0 : regs[raddr1];
assign rdata2 = raddr2 == 5'd0 ? 32'd0 : regs[raddr2];
endmodule

`timescale 1ns/1ps

// RV32I Load/Store Unit
//
// Supported instructions:
// LB, LH, LW, LBU, LHU
// SB, SH, SW
//
// Features:
// 1. CPU-side valid/ready interface.
// 2. Data-memory valid/ready interface.
// 3. Byte lane selection and write strobes.
// 4. Signed and unsigned load extension.
// 5. Misaligned access detection.
// 6. Access fault reporting.
// 7. Illegal memory funct3 detection.
// 8. One outstanding transaction.
//
// Address contract:
// - CPU supplies byte address.
// - LSU aligns the address before sending it to DMEM Adapter.
// - LSU handles byte offsets.
// - DMEM Adapter returns a complete 32-bit word.

module rv32i_lsu (

    input  wire        clk,
    input  wire        rst_n,

    // ================================================
    // CPU request interface
    // ================================================

    input  wire        req_valid,
    output wire        req_ready,

    input  wire [31:0] req_addr,
    input  wire        req_write,
    input  wire [2:0]  req_funct3,
    input  wire [31:0] req_wdata,
    input  wire [31:0] req_instr,

    // ================================================
    // CPU response interface
    // ================================================

    output wire        rsp_valid,
    input  wire        rsp_ready,

    output wire [31:0] rsp_rdata,
    output wire        rsp_err,
    output wire [3:0]  rsp_cause,
    output wire [31:0] rsp_tval,

    // ================================================
    // DMEM Adapter request interface
    // ================================================

    output wire        dmem_req_valid,
    input  wire        dmem_req_ready,

    output wire [31:0] dmem_req_addr,
    output wire        dmem_req_write,
    output wire [31:0] dmem_req_wdata,
    output wire [3:0]  dmem_req_wstrb,

    // ================================================
    // DMEM Adapter response interface
    // ================================================

    input  wire        dmem_rsp_valid,
    output wire        dmem_rsp_ready,

    input  wire [31:0] dmem_rsp_rdata,
    input  wire        dmem_rsp_err
);

    // ================================================
    // Exception causes (RISC-V machine exception codes)
    // ================================================

    localparam [3:0] CAUSE_ILLEGAL_INSTR = 4'd2;

    localparam [3:0] CAUSE_LOAD_MISALIGNED = 4'd4;
    localparam [3:0] CAUSE_LOAD_ACCESS    = 4'd5;

    localparam [3:0] CAUSE_STORE_MISALIGNED = 4'd6;
    localparam [3:0] CAUSE_STORE_ACCESS    = 4'd7;

    // ================================================
    // FSM
    // ================================================

    localparam [1:0] ST_IDLE     = 2'd0;
    localparam [1:0] ST_MEM_REQ  = 2'd1;
    localparam [1:0] ST_MEM_WAIT = 2'd2;
    localparam [1:0] ST_RESP     = 2'd3;

    reg [1:0] state;

    // ================================================
    // Latched request information
    // ================================================

    reg [31:0] addr_q;
    reg [2:0]  funct3_q;
    reg        write_q;

    reg [31:0] store_data_q;
    reg [3:0]  store_strb_q;

    // ================================================
    // Response registers
    // ================================================

    reg [31:0] rsp_rdata_q;
    reg        rsp_err_q;
    reg [3:0]  rsp_cause_q;
    reg [31:0] rsp_tval_q;

    // ================================================
    // CPU request handshake
    // ================================================

    wire req_fire;

    assign req_ready =
        rst_n && (state == ST_IDLE);

    assign req_fire =
        req_valid && req_ready;

    // ================================================
    // Instruction type checking
    // ================================================

    wire req_funct3_valid;

    assign req_funct3_valid =
        req_write ?
        (
            (req_funct3 == 3'b000) ||
            (req_funct3 == 3'b001) ||
            (req_funct3 == 3'b010)
        ) :
        (
            (req_funct3 == 3'b000) ||
            (req_funct3 == 3'b001) ||
            (req_funct3 == 3'b010) ||
            (req_funct3 == 3'b100) ||
            (req_funct3 == 3'b101)
        );

    // ================================================
    // Alignment checking
    // ================================================

    wire req_misaligned;

    assign req_misaligned =
        (
            ((req_funct3 == 3'b001) ||
             (req_funct3 == 3'b101))
            && req_addr[0]
        )
        ||
        (
            (req_funct3 == 3'b010)
            && (req_addr[1:0] != 2'b00)
        );

    // ================================================
    // Store byte lane generation
    // ================================================

    reg [3:0] req_wstrb_calc;

    always @(*) begin

        case (req_funct3)

            3'b000:
                req_wstrb_calc = 4'b0001 << req_addr[1:0];

            3'b001:
                req_wstrb_calc = 4'b0011 << req_addr[1:0];

            3'b010:
                req_wstrb_calc = 4'b1111;

            default:
                req_wstrb_calc = 4'b0000;

        endcase

    end

    wire [4:0] req_shift;

    assign req_shift = {req_addr[1:0], 3'b000};

    wire [31:0] shifted_store_data;

    assign shifted_store_data =
        req_wdata << req_shift;

    // ================================================
    // DMEM Adapter request interface
    // ================================================

    wire dmem_req_fire;

    assign dmem_req_valid =
        rst_n && (state == ST_MEM_REQ);

    assign dmem_req_fire =
        dmem_req_valid && dmem_req_ready;

    // Convert byte address into aligned word address.
    assign dmem_req_addr =
        {addr_q[31:2], 2'b00};

    assign dmem_req_write =
        write_q;

    assign dmem_req_wdata =
        store_data_q;

    assign dmem_req_wstrb =
        store_strb_q;

    // ================================================
    // DMEM Adapter response interface
    // ================================================

    wire dmem_rsp_fire;

    assign dmem_rsp_ready =
        rst_n && (state == ST_MEM_WAIT);

    assign dmem_rsp_fire =
        dmem_rsp_valid && dmem_rsp_ready;

    // ================================================
    // Load data extraction
    // ================================================

    wire [4:0] load_shift;

    assign load_shift = {addr_q[1:0], 3'b000};

    wire [31:0] shifted_load_data;

    assign shifted_load_data =
        dmem_rsp_rdata >> load_shift;

    reg [31:0] load_result;

    always @(*) begin

        case (funct3_q)

            // LB
            3'b000:
                load_result =
                    {{24{shifted_load_data[7]}},
                     shifted_load_data[7:0]};

            // LH
            3'b001:
                load_result =
                    {{16{shifted_load_data[15]}},
                     shifted_load_data[15:0]};

            // LW
            3'b010:
                load_result = shifted_load_data;

            // LBU
            3'b100:
                load_result =
                    {24'b0, shifted_load_data[7:0]};

            // LHU
            3'b101:
                load_result =
                    {16'b0, shifted_load_data[15:0]};

            default:
                load_result = 32'd0;

        endcase

    end

    // ================================================
    // CPU response interface
    // ================================================

    assign rsp_valid =
        rst_n && (state == ST_RESP);

    assign rsp_rdata =
        rsp_rdata_q;

    assign rsp_err =
        rsp_valid && rsp_err_q;

    assign rsp_cause =
        rsp_cause_q;

    assign rsp_tval =
        rsp_tval_q;

    // ================================================
    // Main FSM
    // ================================================

    always @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            state <= ST_IDLE;

            addr_q <= 32'd0;
            funct3_q <= 3'd0;
            write_q <= 1'b0;

            store_data_q <= 32'd0;
            store_strb_q <= 4'd0;

            rsp_rdata_q <= 32'd0;
            rsp_err_q <= 1'b0;
            rsp_cause_q <= 4'd0;
            rsp_tval_q <= 32'd0;

        end else begin

            case (state)

                // ====================================
                // IDLE
                // ====================================

                ST_IDLE: begin

                    if (req_fire) begin

                        // Invalid memory instruction.
                        if (!req_funct3_valid) begin

                            rsp_rdata_q <= 32'd0;
                            rsp_err_q <= 1'b1;

                            rsp_cause_q <=
                                CAUSE_ILLEGAL_INSTR;

                            rsp_tval_q <= req_instr;

                            state <= ST_RESP;

                        end

                        // Misaligned access.
                        else if (req_misaligned) begin

                            rsp_rdata_q <= 32'd0;
                            rsp_err_q <= 1'b1;

                            rsp_cause_q <= req_write ?
                                CAUSE_STORE_MISALIGNED :
                                CAUSE_LOAD_MISALIGNED;

                            rsp_tval_q <= req_addr;

                            state <= ST_RESP;

                        end

                        // Normal memory request.
                        else begin

                            addr_q <= req_addr;
                            funct3_q <= req_funct3;
                            write_q <= req_write;

                            store_data_q <=
                                req_write ?
                                shifted_store_data :
                                32'd0;

                            store_strb_q <=
                                req_write ?
                                req_wstrb_calc :
                                4'd0;

                            state <= ST_MEM_REQ;

                        end

                    end

                end

                // ====================================
                // Send request to DMEM Adapter
                // ====================================

                ST_MEM_REQ: begin

                    if (dmem_req_fire) begin

                        state <= ST_MEM_WAIT;

                    end

                end

                // ====================================
                // Wait for memory response
                // ====================================

                ST_MEM_WAIT: begin

                    if (dmem_rsp_fire) begin

                        if (dmem_rsp_err) begin

                            rsp_rdata_q <= 32'd0;
                            rsp_err_q <= 1'b1;

                            rsp_cause_q <= write_q ?
                                CAUSE_STORE_ACCESS :
                                CAUSE_LOAD_ACCESS;

                            rsp_tval_q <= addr_q;

                        end

                        else begin

                            rsp_err_q <= 1'b0;
                            rsp_cause_q <= 4'd0;
                            rsp_tval_q <= 32'd0;

                            if (write_q) begin

                                rsp_rdata_q <= 32'd0;

                            end else begin

                                rsp_rdata_q <= load_result;

                            end

                        end

                        state <= ST_RESP;

                    end

                end

                // ====================================
                // CPU response
                // ====================================

                ST_RESP: begin

                    if (rsp_ready) begin

                        rsp_err_q <= 1'b0;
                        rsp_cause_q <= 4'd0;
                        rsp_tval_q <= 32'd0;

                        state <= ST_IDLE;

                    end

                end

                // ====================================
                // Recovery
                // ====================================

                default: begin

                    state <= ST_IDLE;

                    rsp_err_q <= 1'b0;
                    rsp_cause_q <= 4'd0;
                    rsp_tval_q <= 32'd0;

                end

            endcase

        end

    end

endmodule
`timescale 1ns/1ps
// RV32I machine-mode CSR subset, independent of the pipeline.
// CSR reads/legality are combinational. Writes take effect only at commit.
// The future precise-trap controller owns trap_enter, mret_valid and retire_valid.
// IRQ inputs must already be synchronized to clk by the platform.
module rv32i_csr #(
    parameter [31:0] TRAP_VECTOR_RESET = 32'h00000100,
    parameter [31:0] HART_ID = 32'd0
)(
    input  wire        clk,
    input  wire        rst_n,

    input  wire        csr_valid,
    input  wire        csr_commit,
    input  wire [11:0] csr_addr,
    input  wire [2:0]  csr_funct3,
    // Raw instruction bits [19:15] (rs1 index or zimm).
    input  wire [4:0]  csr_src_field,
    input  wire [31:0] csr_rs1_value,
    output reg  [31:0] csr_rdata,
    output wire        csr_illegal,

    // Committed trap/return events, supplied by precise-trap control.
    input  wire        trap_enter,
    input  wire [31:0] trap_pc,
    input  wire [31:0] trap_cause,
    input  wire [31:0] trap_tval,
    output wire [31:0] trap_vector,
    input  wire        mret_valid,
    output wire [31:0] mret_pc,

    // Level-sensitive raw pending inputs. No interrupt is taken here.
    input  wire        irq_software,
    input  wire        irq_timer,
    input  wire        irq_external,
    output wire        irq_pending,
    output reg  [31:0] irq_cause,

    // One pulse per successfully retired instruction (including MRET).
    input  wire        retire_valid
);

    localparam [11:0] CSR_MSTATUS       = 12'h300;
    localparam [11:0] CSR_MISA          = 12'h301;
    localparam [11:0] CSR_MIE           = 12'h304;
    localparam [11:0] CSR_MTVEC         = 12'h305;
    localparam [11:0] CSR_MSTATUSH      = 12'h310;
    localparam [11:0] CSR_MCOUNTINHIBIT = 12'h320;
    localparam [11:0] CSR_MSCRATCH      = 12'h340;
    localparam [11:0] CSR_MEPC          = 12'h341;
    localparam [11:0] CSR_MCAUSE        = 12'h342;
    localparam [11:0] CSR_MTVAL         = 12'h343;
    localparam [11:0] CSR_MIP           = 12'h344;
    localparam [11:0] CSR_MCYCLE        = 12'hB00;
    localparam [11:0] CSR_MINSTRET      = 12'hB02;
    localparam [11:0] CSR_MCYCLEH       = 12'hB80;
    localparam [11:0] CSR_MINSTRETH     = 12'hB82;
    localparam [11:0] CSR_MVENDORID     = 12'hF11;
    localparam [11:0] CSR_MARCHID       = 12'hF12;
    localparam [11:0] CSR_MIMPID        = 12'hF13;
    localparam [11:0] CSR_MHARTID       = 12'hF14;
    localparam [11:0] CSR_MCONFIGPTR    = 12'hF15;

    // M-mode only: MPP=11, unsupported status bits read zero.
    reg mstatus_mie, mstatus_mpie;
    wire [31:0] mstatus_value = 32'h00001800 |
                               (mstatus_mie ? 32'h00000008 : 32'd0) |
                               (mstatus_mpie ? 32'h00000080 : 32'd0);
    // Only the three standard M-mode interrupt enable bits are implemented.
    reg [31:0] mie_q;
    wire [31:0] mip_value = (irq_external ? 32'h00000800 : 32'd0) |
                            (irq_timer    ? 32'h00000080 : 32'd0) |
                            (irq_software ? 32'h00000008 : 32'd0);
    wire [31:0] irq_enabled = mie_q & mip_value;
    assign irq_pending = rst_n && mstatus_mie && (|irq_enabled);
    always @(*) begin
        irq_cause = 32'd0;
        if (irq_pending) begin
            // Standard fixed priority: MEI > MSI > MTI.
            if (irq_enabled[11]) irq_cause = 32'h8000000B;
            else if (irq_enabled[3]) irq_cause = 32'h80000003;
            else if (irq_enabled[7]) irq_cause = 32'h80000007;
        end
    end

    reg [31:0] mtvec_q, mscratch_q, mepc_q, mcause_q, mtval_q;
    assign trap_vector = mtvec_q; // Direct mode only.
    assign mret_pc = mepc_q;
    reg [63:0] mcycle_q, minstret_q;
    reg inhibit_cy, inhibit_ir;

    // Decode the implemented CSR address space. All reads have no side effects.
    reg known_addr;
    always @(*) begin
        known_addr = 1'b1;
        csr_rdata = 32'd0;
        case (csr_addr)
            CSR_MSTATUS:       csr_rdata = mstatus_value;
            CSR_MISA:          csr_rdata = 32'h40000100; // RV32, I
            CSR_MIE:           csr_rdata = mie_q;
            CSR_MTVEC:         csr_rdata = mtvec_q;
            CSR_MSTATUSH:      csr_rdata = 32'd0;
            CSR_MCOUNTINHIBIT: csr_rdata = {29'd0,inhibit_ir,1'b0,inhibit_cy};
            CSR_MSCRATCH:      csr_rdata = mscratch_q;
            CSR_MEPC:          csr_rdata = mepc_q;
            CSR_MCAUSE:        csr_rdata = mcause_q;
            CSR_MTVAL:         csr_rdata = mtval_q;
            CSR_MIP:           csr_rdata = mip_value;
            CSR_MCYCLE:        csr_rdata = mcycle_q[31:0];
            CSR_MCYCLEH:       csr_rdata = mcycle_q[63:32];
            CSR_MINSTRET:      csr_rdata = minstret_q[31:0];
            CSR_MINSTRETH:     csr_rdata = minstret_q[63:32];
            CSR_MVENDORID,
            CSR_MARCHID,
            CSR_MIMPID,
            CSR_MCONFIGPTR:    csr_rdata = 32'd0;
            CSR_MHARTID:       csr_rdata = HART_ID;
            default: begin
                known_addr = 1'b0;
                csr_rdata = 32'd0;
            end
        endcase
    end

    // All six Zicsr operations. For set/clear, the *encoded* source
    // field being zero suppresses the write, not its runtime value.
    wire [31:0] csr_operand = csr_funct3[2] ? {27'd0,csr_src_field} :
                             (csr_src_field == 5'd0 ? 32'd0 : csr_rs1_value);
    reg op_valid, write_intent;
    reg [31:0] write_value;
    always @(*) begin
        op_valid = 1'b1;
        write_intent = 1'b0;
        write_value = csr_rdata;
        case (csr_funct3)
            3'b001, 3'b101: begin // CSRRW / CSRRWI
                write_intent = 1'b1;
                write_value = csr_operand;
            end
            3'b010, 3'b110: begin // CSRRS / CSRRSI
                write_intent = (csr_src_field != 0);
                write_value = csr_rdata | csr_operand;
            end
            3'b011, 3'b111: begin // CSRRC / CSRRCI
                write_intent = (csr_src_field != 0);
                write_value = csr_rdata & ~csr_operand;
            end
            default: op_valid = 1'b0;
        endcase
    end

    // Address bits [11:10]=11 identify read-only CSR addresses.
    // misa/mstatush/mip are legal addresses with fixed/read-only fields;
    // writing those addresses is legal, but their fixed fields do not change.
    assign csr_illegal = csr_valid &&
                         (!known_addr || !op_valid ||
                         ((csr_addr[11:10] == 2'b11) && write_intent));
    wire csr_write_fire = rst_n && csr_valid && csr_commit &&
                          !csr_illegal && write_intent &&
                          !trap_enter && !mret_valid;

    // Control state: trap > return > CSR commit.
    // Trap and MRET should be mutually exclusive in the core.
    wire unused_trap_pc_lsb = &{1'b0, trap_pc[1:0]};
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mstatus_mie  <= 1'b0;
            mstatus_mpie <= 1'b0;
            mtvec_q      <= TRAP_VECTOR_RESET & 32'hFFFFFFFC;
            mie_q        <= 32'd0;
            mscratch_q   <= 32'd0;
            mepc_q       <= 32'd0;
            mcause_q     <= 32'd0;
            mtval_q      <= 32'd0;
            inhibit_cy   <= 1'b0;
            inhibit_ir   <= 1'b0;
        end else if (trap_enter) begin
            mstatus_mpie <= mstatus_mie;
            mstatus_mie  <= 1'b0;
            mepc_q       <= trap_pc & 32'hFFFFFFFC;
            mcause_q     <= trap_cause;
            mtval_q      <= trap_tval;
        end else if (mret_valid) begin
            mstatus_mie  <= mstatus_mpie;
            mstatus_mpie <= 1'b1;
        end else if (csr_write_fire) begin
            case (csr_addr)
                CSR_MSTATUS: begin
                    mstatus_mie  <= write_value[3];
                    mstatus_mpie <= write_value[7];
                end
                CSR_MIE:           mie_q      <= write_value & 32'h00000888;
                CSR_MTVEC:         mtvec_q    <= write_value & 32'hFFFFFFFC;
                CSR_MEPC:          mepc_q     <= write_value & 32'hFFFFFFFC;
                CSR_MSCRATCH:      mscratch_q <= write_value;
                CSR_MCAUSE:        mcause_q   <= write_value;
                CSR_MTVAL:         mtval_q    <= write_value;
                CSR_MCOUNTINHIBIT: begin
                    inhibit_cy <= write_value[0];
                    inhibit_ir <= write_value[2];
                end
                default: begin end // Including constant CSR fields and counters.
            endcase
        end
    end

    // Counter writes take precedence over automatic increments.
    // RV32 accesses the two halves independently; carry propagates on increment.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mcycle_q   <= 64'd0;
            minstret_q <= 64'd0;
        end else begin
            if (csr_write_fire && csr_addr == CSR_MCYCLE)
                mcycle_q[31:0] <= write_value;
            else if (csr_write_fire && csr_addr == CSR_MCYCLEH)
                mcycle_q[63:32] <= write_value;
            else if (!inhibit_cy)
                mcycle_q <= mcycle_q + 64'd1;

            if (csr_write_fire && csr_addr == CSR_MINSTRET)
                minstret_q[31:0] <= write_value;
            else if (csr_write_fire && csr_addr == CSR_MINSTRETH)
                minstret_q[63:32] <= write_value;
            else if (retire_valid && !inhibit_ir)
                minstret_q <= minstret_q + 64'd1;
        end
    end
endmodule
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
`timescale 1ns/1ps
// Exact modulo-2^32 addition with four-bit groups and parallel group carries.
// All group carries are expanded independently (not a 32-bit ripple).
module rv32i_target_add32_v73 (
    input wire [31:0] a, b,
    output wire [31:0] sum
);
    wire [6:0] group_g;
    wire [6:1] group_p;
    wire [7:0] carry;
    assign carry[0] = 1'b0;
    genvar k;
    generate
        for (k=0; k<7; k=k+1) begin : g_generate
            wire [3:0] g = a[4*k +: 4] & b[4*k +: 4];
            wire [3:1] p = a[4*k+1 +: 3] | b[4*k+1 +: 3];
            assign group_g[k] = g[3] | (p[3] & g[2]) |
                (p[3] & p[2] & g[1]) | (p[3] & p[2] & p[1] & g[0]);
        end
        for (k=1; k<7; k=k+1) begin : g_propagate
            assign group_p[k] = &(a[4*k +: 4] | b[4*k +: 4]);
        end
        for (k=0; k<8; k=k+1) begin : g_sum
            assign sum[4*k +: 4] = a[4*k +: 4] + b[4*k +: 4] + {3'b000, carry[k]};
        end
    endgenerate

    assign carry[1] = (group_g[0]);
    assign carry[2] = (group_g[1]) |
                       (group_p[1] & group_g[0]);
    assign carry[3] = (group_g[2]) |
                       (group_p[2] & group_g[1]) |
                       (group_p[2] & group_p[1] & group_g[0]);
    assign carry[4] = (group_g[3]) |
                       (group_p[3] & group_g[2]) |
                       (group_p[3] & group_p[2] & group_g[1]) |
                       (group_p[3] & group_p[2] & group_p[1] & group_g[0]);
    assign carry[5] = (group_g[4]) |
                       (group_p[4] & group_g[3]) |
                       (group_p[4] & group_p[3] & group_g[2]) |
                       (group_p[4] & group_p[3] & group_p[2] & group_g[1]) |
                       (group_p[4] & group_p[3] & group_p[2] & group_p[1] & group_g[0]);
    assign carry[6] = (group_g[5]) |
                       (group_p[5] & group_g[4]) |
                       (group_p[5] & group_p[4] & group_g[3]) |
                       (group_p[5] & group_p[4] & group_p[3] & group_g[2]) |
                       (group_p[5] & group_p[4] & group_p[3] & group_p[2] & group_g[1]) |
                       (group_p[5] & group_p[4] & group_p[3] & group_p[2] & group_p[1] & group_g[0]);
    assign carry[7] = (group_g[6]) |
                       (group_p[6] & group_g[5]) |
                       (group_p[6] & group_p[5] & group_g[4]) |
                       (group_p[6] & group_p[5] & group_p[4] & group_g[3]) |
                       (group_p[6] & group_p[5] & group_p[4] & group_p[3] & group_g[2]) |
                       (group_p[6] & group_p[5] & group_p[4] & group_p[3] & group_p[2] & group_g[1]) |
                       (group_p[6] & group_p[5] & group_p[4] & group_p[3] & group_p[2] & group_p[1] & group_g[0]);
endmodule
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
`timescale 1ns/1ps
// Full mutable budget two-bit Bimodal baseline; identical reset and training rules.
module rv32i_bayes_bimodal_ref #(
    parameter integer INDEX_BITS = 5
)(
    input wire clk, rst_n, query_valid,
    input wire [31:0] query_pc,
    output wire pred_taken,
    input wire update_valid,
    input wire [31:0] update_pc,
    input wire update_taken
);
    localparam integer BITS = INDEX_BITS + 7;
    localparam integer N = 1 << BITS;
    // Upper PC bits intentionally alias in an untagged Bimodal table.
    wire unused_pc_upper = &{1'b0,query_pc[31:BITS+2],update_pc[31:BITS+2]};
    reg [2*N-1:0] counters;
    wire [BITS-1:0] qi = query_pc[BITS+1:2], ui = update_pc[BITS+1:2];
    wire [1:0] c = counters[{ui,1'b0} +: 2];
    assign pred_taken = rst_n && query_valid && (query_pc[1:0] == 0) && counters[{qi,1'b1}];

    always @(posedge clk or negedge rst_n) begin
        /* verilator lint_off WIDTHCONCAT */
        if (!rst_n) counters <= {N{2'b01}};
        /* verilator lint_on WIDTHCONCAT */
        else if (update_valid && update_pc[1:0] == 0) begin
            if (update_taken && c != 2'd3) counters[{ui,1'b0} +: 2] <= c + 2'd1;
            else if (!update_taken && c != 2'd0) counters[{ui,1'b0} +: 2] <= c - 2'd1;
        end
    end
endmodule
`timescale 1ns/1ps
// One exact-tagged context bank: two combinational reads, one synchronous write.
// Reset only the valid bits. Unwritten payload is inaccessible through a miss.
module rv32i_bayes_context_bank #(
    parameter integer INDEX_BITS = 5,
    parameter integer HIST_BITS = 4
)(
    input wire clk, rst_n,
    input wire [29:0] query_word,
    input wire [HIST_BITS-1:0] query_hist,
    output wire [7:0] query_count,
    input wire [29:0] update_word,
    input wire [HIST_BITS-1:0] update_hist,
    output wire [7:0] update_count,
    input wire train,
    input wire [7:0] train_count
);
    localparam integer N = 1 << INDEX_BITS;
    localparam integer TAG_BITS = 30 - INDEX_BITS;
    localparam integer KEY_BITS = TAG_BITS + HIST_BITS;

    reg [N-1:0] valid_q;
    reg [KEY_BITS+7:0] ram [0:N-1];

    wire [INDEX_BITS-1:0] qh, uh;
    generate
        if (HIST_BITS >= INDEX_BITS) begin : g_truncate
            assign qh = query_hist[INDEX_BITS-1:0];
            assign uh = update_hist[INDEX_BITS-1:0];
        end else begin : g_extend
            assign qh = {{(INDEX_BITS-HIST_BITS){1'b0}},query_hist};
            assign uh = {{(INDEX_BITS-HIST_BITS){1'b0}},update_hist};
        end
    endgenerate

    wire [INDEX_BITS-1:0] qi = query_word[INDEX_BITS-1:0] ^ qh;
    wire [INDEX_BITS-1:0] ui = update_word[INDEX_BITS-1:0] ^ uh;
    wire [KEY_BITS-1:0] qkey = {query_word[29:INDEX_BITS],query_hist};
    wire [KEY_BITS-1:0] ukey = {update_word[29:INDEX_BITS],update_hist};
    wire [KEY_BITS+7:0] qr = ram[qi];
    wire [KEY_BITS+7:0] ur = ram[ui];
    wire qhit = valid_q[qi] && (qr[KEY_BITS+7:8] == qkey);
    wire uhit = valid_q[ui] && (ur[KEY_BITS+7:8] == ukey);
    assign query_count = qhit ? qr[7:0] : 8'd0;
    assign update_count = uhit ? ur[7:0] : 8'd0;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) valid_q <= {N{1'b0}};
        else if (train) valid_q[ui] <= 1'b1;
    end

    always @(posedge clk) begin
        if (train) ram[ui] <= {ukey,train_count};
    end
endmodule
`timescale 1ns/1ps
// V4 LogGuard direction-only hardware prototype.
// INDEX_BITS = 5/6/7 => common 1/2/4 KiB mutable-state ceilings.
// BASE_EXTRA = 2 (LogGuard), 3 (LogGuardWide).
// query: asynchronous, non-mutating. Sample pred_meta with accepted lookup.
// update: exactly once per resolved conditional branch; use that lookup's
// captured {local_history, global_history}. No wrong-path training.
// Query and update may occur together: query observes old state before edge.
// Training read-modify-writes the CURRENT matching entries for captured keys,
// never writes stale saved counters. If evicted, allocate with fresh counts.
// This is identical to V4 when each lookup resolves before the next lookup.
// Overlapping predictions are a separate integration/performance experiment.
module rv32i_bayes_logguard #(
    parameter integer INDEX_BITS = 5,
    parameter integer BASE_EXTRA = 2,
    parameter QUERY_PIPELINED = 1'b0
)(
    input wire clk, rst_n,
    input wire query_valid,
    input wire query_fire,
    input wire [31:0] query_pc,
    output wire pred_taken,
    output wire pred_profile_hit,
    output wire pred_base_taken,
    output wire [15:0] pred_meta,
    input wire update_valid,
    input wire [31:0] update_pc,
    input wire update_taken,
    input wire [15:0] update_meta
);
    localparam integer N = 1 << INDEX_BITS;
    localparam integer TAG_BITS = 30 - INDEX_BITS;
    localparam integer BASE_BITS = INDEX_BITS + BASE_EXTRA;
    localparam integer BN = 1 << BASE_BITS;
    localparam integer PW = TAG_BITS + 8 + 8 + 25;
    wire q_ok = rst_n && query_valid && (query_pc[1:0] == 2'b00);
    wire train = rst_n && update_valid && (update_pc[1:0] == 2'b00);
    wire [29:0] qw = query_pc[31:2], uw = update_pc[31:2];
    wire [INDEX_BITS-1:0] qi = qw[INDEX_BITS-1:0], ui = uw[INDEX_BITS-1:0];
    wire [TAG_BITS-1:0] qtag = qw[29:INDEX_BITS], utag = uw[29:INDEX_BITS];

    // Profile payload: tag, local history, T/NT counts, five log deficits.
    reg [PW-1:0] profile [0:N-1];
    reg [N-1:0] valid_q;
    reg [8-1:0] ghr_q;
    reg [2*BN-1:0] base_q;

    wire [PW-1:0] qr = profile[qi], ur = profile[ui];
    wire qhit = valid_q[qi] && (qr[PW-1:41] == qtag);
    wire uhit = valid_q[ui] && (ur[PW-1:41] == utag);
    wire [7:0] qlocal = qhit ? qr[40:33] : 8'd0;
    wire [7:0] ulocal = uhit ? ur[40:33] : 8'd0;
    wire unused_ulocal_msb = ulocal[7];
    wire [7:0] qpc_count = qhit ? qr[32:25] : 8'd0;
    wire [7:0] upc_count = uhit ? ur[32:25] : 8'd0;
    wire [24:0] q_deficits = qhit ? qr[24:0] : 25'd0;
    wire [24:0] u_deficits = uhit ? ur[24:0] : 25'd0;

    // Packed expert order: PC in lowest byte/5-bit field, L4,L8,G4,G8.
    wire [39:0] q_counts, u_counts, new_counts;
    assign q_counts[7:0] = qpc_count;
    assign u_counts[7:0] = upc_count;

    rv32i_bayes_context_bank #(.INDEX_BITS(INDEX_BITS),.HIST_BITS(4)) u_l4 (
        .clk(clk),.rst_n(rst_n),.query_word(qw),.query_hist(qlocal[3:0]),
        .query_count(q_counts[15:8]),.update_word(uw),.update_hist(update_meta[11:8]),
        .update_count(u_counts[15:8]),.train(train),.train_count(new_counts[15:8]));
    rv32i_bayes_context_bank #(.INDEX_BITS(INDEX_BITS),.HIST_BITS(8)) u_l8 (
        .clk(clk),.rst_n(rst_n),.query_word(qw),.query_hist(qlocal),
        .query_count(q_counts[23:16]),.update_word(uw),.update_hist(update_meta[15:8]),
        .update_count(u_counts[23:16]),.train(train),.train_count(new_counts[23:16]));
    rv32i_bayes_context_bank #(.INDEX_BITS(INDEX_BITS),.HIST_BITS(4)) u_g4 (
        .clk(clk),.rst_n(rst_n),.query_word(qw),.query_hist(ghr_q[3:0]),
        .query_count(q_counts[31:24]),.update_word(uw),.update_hist(update_meta[3:0]),
        .update_count(u_counts[31:24]),.train(train),.train_count(new_counts[31:24]));
    rv32i_bayes_context_bank #(.INDEX_BITS(INDEX_BITS),.HIST_BITS(8)) u_g8 (
        .clk(clk),.rst_n(rst_n),.query_word(qw),.query_hist(ghr_q),
        .query_count(q_counts[39:32]),.update_word(uw),.update_hist(update_meta[7:0]),
        .update_count(u_counts[39:32]),.train(train),.train_count(new_counts[39:32]));

// Generated from frozen V4 constants. Do not hand edit.
// Include inside a module; no runtime floating point or division.
function automatic [7:0] bayes_prob(input [7:0] x);
    begin
        case (x)
            8'h00: bayes_prob = 8'd128;
            8'h01: bayes_prob = 8'd85;
            8'h02: bayes_prob = 8'd64;
            8'h03: bayes_prob = 8'd51;
            8'h04: bayes_prob = 8'd43;
            8'h05: bayes_prob = 8'd37;
            8'h06: bayes_prob = 8'd32;
            8'h07: bayes_prob = 8'd28;
            8'h08: bayes_prob = 8'd26;
            8'h09: bayes_prob = 8'd23;
            8'h0a: bayes_prob = 8'd21;
            8'h0b: bayes_prob = 8'd20;
            8'h0c: bayes_prob = 8'd18;
            8'h0d: bayes_prob = 8'd17;
            8'h0e: bayes_prob = 8'd16;
            8'h0f: bayes_prob = 8'd15;
            8'h10: bayes_prob = 8'd171;
            8'h11: bayes_prob = 8'd128;
            8'h12: bayes_prob = 8'd102;
            8'h13: bayes_prob = 8'd85;
            8'h14: bayes_prob = 8'd73;
            8'h15: bayes_prob = 8'd64;
            8'h16: bayes_prob = 8'd57;
            8'h17: bayes_prob = 8'd51;
            8'h18: bayes_prob = 8'd47;
            8'h19: bayes_prob = 8'd43;
            8'h1a: bayes_prob = 8'd39;
            8'h1b: bayes_prob = 8'd37;
            8'h1c: bayes_prob = 8'd34;
            8'h1d: bayes_prob = 8'd32;
            8'h1e: bayes_prob = 8'd30;
            8'h1f: bayes_prob = 8'd28;
            8'h20: bayes_prob = 8'd192;
            8'h21: bayes_prob = 8'd154;
            8'h22: bayes_prob = 8'd128;
            8'h23: bayes_prob = 8'd110;
            8'h24: bayes_prob = 8'd96;
            8'h25: bayes_prob = 8'd85;
            8'h26: bayes_prob = 8'd77;
            8'h27: bayes_prob = 8'd70;
            8'h28: bayes_prob = 8'd64;
            8'h29: bayes_prob = 8'd59;
            8'h2a: bayes_prob = 8'd55;
            8'h2b: bayes_prob = 8'd51;
            8'h2c: bayes_prob = 8'd48;
            8'h2d: bayes_prob = 8'd45;
            8'h2e: bayes_prob = 8'd43;
            8'h2f: bayes_prob = 8'd40;
            8'h30: bayes_prob = 8'd205;
            8'h31: bayes_prob = 8'd171;
            8'h32: bayes_prob = 8'd146;
            8'h33: bayes_prob = 8'd128;
            8'h34: bayes_prob = 8'd114;
            8'h35: bayes_prob = 8'd102;
            8'h36: bayes_prob = 8'd93;
            8'h37: bayes_prob = 8'd85;
            8'h38: bayes_prob = 8'd79;
            8'h39: bayes_prob = 8'd73;
            8'h3a: bayes_prob = 8'd68;
            8'h3b: bayes_prob = 8'd64;
            8'h3c: bayes_prob = 8'd60;
            8'h3d: bayes_prob = 8'd57;
            8'h3e: bayes_prob = 8'd54;
            8'h3f: bayes_prob = 8'd51;
            8'h40: bayes_prob = 8'd213;
            8'h41: bayes_prob = 8'd183;
            8'h42: bayes_prob = 8'd160;
            8'h43: bayes_prob = 8'd142;
            8'h44: bayes_prob = 8'd128;
            8'h45: bayes_prob = 8'd116;
            8'h46: bayes_prob = 8'd107;
            8'h47: bayes_prob = 8'd98;
            8'h48: bayes_prob = 8'd91;
            8'h49: bayes_prob = 8'd85;
            8'h4a: bayes_prob = 8'd80;
            8'h4b: bayes_prob = 8'd75;
            8'h4c: bayes_prob = 8'd71;
            8'h4d: bayes_prob = 8'd67;
            8'h4e: bayes_prob = 8'd64;
            8'h4f: bayes_prob = 8'd61;
            8'h50: bayes_prob = 8'd219;
            8'h51: bayes_prob = 8'd192;
            8'h52: bayes_prob = 8'd171;
            8'h53: bayes_prob = 8'd154;
            8'h54: bayes_prob = 8'd140;
            8'h55: bayes_prob = 8'd128;
            8'h56: bayes_prob = 8'd118;
            8'h57: bayes_prob = 8'd110;
            8'h58: bayes_prob = 8'd102;
            8'h59: bayes_prob = 8'd96;
            8'h5a: bayes_prob = 8'd90;
            8'h5b: bayes_prob = 8'd85;
            8'h5c: bayes_prob = 8'd81;
            8'h5d: bayes_prob = 8'd77;
            8'h5e: bayes_prob = 8'd73;
            8'h5f: bayes_prob = 8'd70;
            8'h60: bayes_prob = 8'd224;
            8'h61: bayes_prob = 8'd199;
            8'h62: bayes_prob = 8'd179;
            8'h63: bayes_prob = 8'd163;
            8'h64: bayes_prob = 8'd149;
            8'h65: bayes_prob = 8'd138;
            8'h66: bayes_prob = 8'd128;
            8'h67: bayes_prob = 8'd119;
            8'h68: bayes_prob = 8'd112;
            8'h69: bayes_prob = 8'd105;
            8'h6a: bayes_prob = 8'd100;
            8'h6b: bayes_prob = 8'd94;
            8'h6c: bayes_prob = 8'd90;
            8'h6d: bayes_prob = 8'd85;
            8'h6e: bayes_prob = 8'd81;
            8'h6f: bayes_prob = 8'd78;
            8'h70: bayes_prob = 8'd228;
            8'h71: bayes_prob = 8'd205;
            8'h72: bayes_prob = 8'd186;
            8'h73: bayes_prob = 8'd171;
            8'h74: bayes_prob = 8'd158;
            8'h75: bayes_prob = 8'd146;
            8'h76: bayes_prob = 8'd137;
            8'h77: bayes_prob = 8'd128;
            8'h78: bayes_prob = 8'd120;
            8'h79: bayes_prob = 8'd114;
            8'h7a: bayes_prob = 8'd108;
            8'h7b: bayes_prob = 8'd102;
            8'h7c: bayes_prob = 8'd98;
            8'h7d: bayes_prob = 8'd93;
            8'h7e: bayes_prob = 8'd89;
            8'h7f: bayes_prob = 8'd85;
            8'h80: bayes_prob = 8'd230;
            8'h81: bayes_prob = 8'd209;
            8'h82: bayes_prob = 8'd192;
            8'h83: bayes_prob = 8'd177;
            8'h84: bayes_prob = 8'd165;
            8'h85: bayes_prob = 8'd154;
            8'h86: bayes_prob = 8'd144;
            8'h87: bayes_prob = 8'd136;
            8'h88: bayes_prob = 8'd128;
            8'h89: bayes_prob = 8'd121;
            8'h8a: bayes_prob = 8'd115;
            8'h8b: bayes_prob = 8'd110;
            8'h8c: bayes_prob = 8'd105;
            8'h8d: bayes_prob = 8'd100;
            8'h8e: bayes_prob = 8'd96;
            8'h8f: bayes_prob = 8'd92;
            8'h90: bayes_prob = 8'd233;
            8'h91: bayes_prob = 8'd213;
            8'h92: bayes_prob = 8'd197;
            8'h93: bayes_prob = 8'd183;
            8'h94: bayes_prob = 8'd171;
            8'h95: bayes_prob = 8'd160;
            8'h96: bayes_prob = 8'd151;
            8'h97: bayes_prob = 8'd142;
            8'h98: bayes_prob = 8'd135;
            8'h99: bayes_prob = 8'd128;
            8'h9a: bayes_prob = 8'd122;
            8'h9b: bayes_prob = 8'd116;
            8'h9c: bayes_prob = 8'd111;
            8'h9d: bayes_prob = 8'd107;
            8'h9e: bayes_prob = 8'd102;
            8'h9f: bayes_prob = 8'd98;
            8'ha0: bayes_prob = 8'd235;
            8'ha1: bayes_prob = 8'd217;
            8'ha2: bayes_prob = 8'd201;
            8'ha3: bayes_prob = 8'd188;
            8'ha4: bayes_prob = 8'd176;
            8'ha5: bayes_prob = 8'd166;
            8'ha6: bayes_prob = 8'd156;
            8'ha7: bayes_prob = 8'd148;
            8'ha8: bayes_prob = 8'd141;
            8'ha9: bayes_prob = 8'd134;
            8'haa: bayes_prob = 8'd128;
            8'hab: bayes_prob = 8'd122;
            8'hac: bayes_prob = 8'd117;
            8'had: bayes_prob = 8'd113;
            8'hae: bayes_prob = 8'd108;
            8'haf: bayes_prob = 8'd104;
            8'hb0: bayes_prob = 8'd236;
            8'hb1: bayes_prob = 8'd219;
            8'hb2: bayes_prob = 8'd205;
            8'hb3: bayes_prob = 8'd192;
            8'hb4: bayes_prob = 8'd181;
            8'hb5: bayes_prob = 8'd171;
            8'hb6: bayes_prob = 8'd162;
            8'hb7: bayes_prob = 8'd154;
            8'hb8: bayes_prob = 8'd146;
            8'hb9: bayes_prob = 8'd140;
            8'hba: bayes_prob = 8'd134;
            8'hbb: bayes_prob = 8'd128;
            8'hbc: bayes_prob = 8'd123;
            8'hbd: bayes_prob = 8'd118;
            8'hbe: bayes_prob = 8'd114;
            8'hbf: bayes_prob = 8'd110;
            8'hc0: bayes_prob = 8'd238;
            8'hc1: bayes_prob = 8'd222;
            8'hc2: bayes_prob = 8'd208;
            8'hc3: bayes_prob = 8'd196;
            8'hc4: bayes_prob = 8'd185;
            8'hc5: bayes_prob = 8'd175;
            8'hc6: bayes_prob = 8'd166;
            8'hc7: bayes_prob = 8'd158;
            8'hc8: bayes_prob = 8'd151;
            8'hc9: bayes_prob = 8'd145;
            8'hca: bayes_prob = 8'd139;
            8'hcb: bayes_prob = 8'd133;
            8'hcc: bayes_prob = 8'd128;
            8'hcd: bayes_prob = 8'd123;
            8'hce: bayes_prob = 8'd119;
            8'hcf: bayes_prob = 8'd115;
            8'hd0: bayes_prob = 8'd239;
            8'hd1: bayes_prob = 8'd224;
            8'hd2: bayes_prob = 8'd211;
            8'hd3: bayes_prob = 8'd199;
            8'hd4: bayes_prob = 8'd189;
            8'hd5: bayes_prob = 8'd179;
            8'hd6: bayes_prob = 8'd171;
            8'hd7: bayes_prob = 8'd163;
            8'hd8: bayes_prob = 8'd156;
            8'hd9: bayes_prob = 8'd149;
            8'hda: bayes_prob = 8'd143;
            8'hdb: bayes_prob = 8'd138;
            8'hdc: bayes_prob = 8'd133;
            8'hdd: bayes_prob = 8'd128;
            8'hde: bayes_prob = 8'd124;
            8'hdf: bayes_prob = 8'd119;
            8'he0: bayes_prob = 8'd240;
            8'he1: bayes_prob = 8'd226;
            8'he2: bayes_prob = 8'd213;
            8'he3: bayes_prob = 8'd202;
            8'he4: bayes_prob = 8'd192;
            8'he5: bayes_prob = 8'd183;
            8'he6: bayes_prob = 8'd175;
            8'he7: bayes_prob = 8'd167;
            8'he8: bayes_prob = 8'd160;
            8'he9: bayes_prob = 8'd154;
            8'hea: bayes_prob = 8'd148;
            8'heb: bayes_prob = 8'd142;
            8'hec: bayes_prob = 8'd137;
            8'hed: bayes_prob = 8'd132;
            8'hee: bayes_prob = 8'd128;
            8'hef: bayes_prob = 8'd124;
            8'hf0: bayes_prob = 8'd241;
            8'hf1: bayes_prob = 8'd228;
            8'hf2: bayes_prob = 8'd216;
            8'hf3: bayes_prob = 8'd205;
            8'hf4: bayes_prob = 8'd195;
            8'hf5: bayes_prob = 8'd186;
            8'hf6: bayes_prob = 8'd178;
            8'hf7: bayes_prob = 8'd171;
            8'hf8: bayes_prob = 8'd164;
            8'hf9: bayes_prob = 8'd158;
            8'hfa: bayes_prob = 8'd152;
            8'hfb: bayes_prob = 8'd146;
            8'hfc: bayes_prob = 8'd141;
            8'hfd: bayes_prob = 8'd137;
            8'hfe: bayes_prob = 8'd132;
            8'hff: bayes_prob = 8'd128;
            default: bayes_prob = 8'd0;
        endcase
    end
endfunction

function automatic [4:0] bayes_cost(input [7:0] x);
    begin
        case (x)
            8'h00: bayes_cost = 5'd4;
            8'h01: bayes_cost = 5'd6;
            8'h02: bayes_cost = 5'd8;
            8'h03: bayes_cost = 5'd9;
            8'h04: bayes_cost = 5'd10;
            8'h05: bayes_cost = 5'd11;
            8'h06: bayes_cost = 5'd12;
            8'h07: bayes_cost = 5'd13;
            8'h08: bayes_cost = 5'd13;
            8'h09: bayes_cost = 5'd14;
            8'h0a: bayes_cost = 5'd14;
            8'h0b: bayes_cost = 5'd15;
            8'h0c: bayes_cost = 5'd15;
            8'h0d: bayes_cost = 5'd16;
            8'h0e: bayes_cost = 5'd16;
            8'h0f: bayes_cost = 5'd16;
            8'h10: bayes_cost = 5'd2;
            8'h11: bayes_cost = 5'd4;
            8'h12: bayes_cost = 5'd5;
            8'h13: bayes_cost = 5'd6;
            8'h14: bayes_cost = 5'd7;
            8'h15: bayes_cost = 5'd8;
            8'h16: bayes_cost = 5'd9;
            8'h17: bayes_cost = 5'd9;
            8'h18: bayes_cost = 5'd10;
            8'h19: bayes_cost = 5'd10;
            8'h1a: bayes_cost = 5'd11;
            8'h1b: bayes_cost = 5'd11;
            8'h1c: bayes_cost = 5'd12;
            8'h1d: bayes_cost = 5'd12;
            8'h1e: bayes_cost = 5'd12;
            8'h1f: bayes_cost = 5'd13;
            8'h20: bayes_cost = 5'd2;
            8'h21: bayes_cost = 5'd3;
            8'h22: bayes_cost = 5'd4;
            8'h23: bayes_cost = 5'd5;
            8'h24: bayes_cost = 5'd6;
            8'h25: bayes_cost = 5'd6;
            8'h26: bayes_cost = 5'd7;
            8'h27: bayes_cost = 5'd7;
            8'h28: bayes_cost = 5'd8;
            8'h29: bayes_cost = 5'd8;
            8'h2a: bayes_cost = 5'd9;
            8'h2b: bayes_cost = 5'd9;
            8'h2c: bayes_cost = 5'd10;
            8'h2d: bayes_cost = 5'd10;
            8'h2e: bayes_cost = 5'd10;
            8'h2f: bayes_cost = 5'd11;
            8'h30: bayes_cost = 5'd1;
            8'h31: bayes_cost = 5'd2;
            8'h32: bayes_cost = 5'd3;
            8'h33: bayes_cost = 5'd4;
            8'h34: bayes_cost = 5'd5;
            8'h35: bayes_cost = 5'd5;
            8'h36: bayes_cost = 5'd6;
            8'h37: bayes_cost = 5'd6;
            8'h38: bayes_cost = 5'd7;
            8'h39: bayes_cost = 5'd7;
            8'h3a: bayes_cost = 5'd8;
            8'h3b: bayes_cost = 5'd8;
            8'h3c: bayes_cost = 5'd8;
            8'h3d: bayes_cost = 5'd9;
            8'h3e: bayes_cost = 5'd9;
            8'h3f: bayes_cost = 5'd9;
            8'h40: bayes_cost = 5'd1;
            8'h41: bayes_cost = 5'd2;
            8'h42: bayes_cost = 5'd3;
            8'h43: bayes_cost = 5'd3;
            8'h44: bayes_cost = 5'd4;
            8'h45: bayes_cost = 5'd5;
            8'h46: bayes_cost = 5'd5;
            8'h47: bayes_cost = 5'd6;
            8'h48: bayes_cost = 5'd6;
            8'h49: bayes_cost = 5'd6;
            8'h4a: bayes_cost = 5'd7;
            8'h4b: bayes_cost = 5'd7;
            8'h4c: bayes_cost = 5'd7;
            8'h4d: bayes_cost = 5'd8;
            8'h4e: bayes_cost = 5'd8;
            8'h4f: bayes_cost = 5'd8;
            8'h50: bayes_cost = 5'd1;
            8'h51: bayes_cost = 5'd2;
            8'h52: bayes_cost = 5'd2;
            8'h53: bayes_cost = 5'd3;
            8'h54: bayes_cost = 5'd3;
            8'h55: bayes_cost = 5'd4;
            8'h56: bayes_cost = 5'd4;
            8'h57: bayes_cost = 5'd5;
            8'h58: bayes_cost = 5'd5;
            8'h59: bayes_cost = 5'd6;
            8'h5a: bayes_cost = 5'd6;
            8'h5b: bayes_cost = 5'd6;
            8'h5c: bayes_cost = 5'd7;
            8'h5d: bayes_cost = 5'd7;
            8'h5e: bayes_cost = 5'd7;
            8'h5f: bayes_cost = 5'd7;
            8'h60: bayes_cost = 5'd1;
            8'h61: bayes_cost = 5'd1;
            8'h62: bayes_cost = 5'd2;
            8'h63: bayes_cost = 5'd3;
            8'h64: bayes_cost = 5'd3;
            8'h65: bayes_cost = 5'd4;
            8'h66: bayes_cost = 5'd4;
            8'h67: bayes_cost = 5'd4;
            8'h68: bayes_cost = 5'd5;
            8'h69: bayes_cost = 5'd5;
            8'h6a: bayes_cost = 5'd5;
            8'h6b: bayes_cost = 5'd6;
            8'h6c: bayes_cost = 5'd6;
            8'h6d: bayes_cost = 5'd6;
            8'h6e: bayes_cost = 5'd7;
            8'h6f: bayes_cost = 5'd7;
            8'h70: bayes_cost = 5'd1;
            8'h71: bayes_cost = 5'd1;
            8'h72: bayes_cost = 5'd2;
            8'h73: bayes_cost = 5'd2;
            8'h74: bayes_cost = 5'd3;
            8'h75: bayes_cost = 5'd3;
            8'h76: bayes_cost = 5'd4;
            8'h77: bayes_cost = 5'd4;
            8'h78: bayes_cost = 5'd4;
            8'h79: bayes_cost = 5'd5;
            8'h7a: bayes_cost = 5'd5;
            8'h7b: bayes_cost = 5'd5;
            8'h7c: bayes_cost = 5'd6;
            8'h7d: bayes_cost = 5'd6;
            8'h7e: bayes_cost = 5'd6;
            8'h7f: bayes_cost = 5'd6;
            8'h80: bayes_cost = 5'd1;
            8'h81: bayes_cost = 5'd1;
            8'h82: bayes_cost = 5'd2;
            8'h83: bayes_cost = 5'd2;
            8'h84: bayes_cost = 5'd3;
            8'h85: bayes_cost = 5'd3;
            8'h86: bayes_cost = 5'd3;
            8'h87: bayes_cost = 5'd4;
            8'h88: bayes_cost = 5'd4;
            8'h89: bayes_cost = 5'd4;
            8'h8a: bayes_cost = 5'd5;
            8'h8b: bayes_cost = 5'd5;
            8'h8c: bayes_cost = 5'd5;
            8'h8d: bayes_cost = 5'd5;
            8'h8e: bayes_cost = 5'd6;
            8'h8f: bayes_cost = 5'd6;
            8'h90: bayes_cost = 5'd1;
            8'h91: bayes_cost = 5'd1;
            8'h92: bayes_cost = 5'd2;
            8'h93: bayes_cost = 5'd2;
            8'h94: bayes_cost = 5'd2;
            8'h95: bayes_cost = 5'd3;
            8'h96: bayes_cost = 5'd3;
            8'h97: bayes_cost = 5'd3;
            8'h98: bayes_cost = 5'd4;
            8'h99: bayes_cost = 5'd4;
            8'h9a: bayes_cost = 5'd4;
            8'h9b: bayes_cost = 5'd5;
            8'h9c: bayes_cost = 5'd5;
            8'h9d: bayes_cost = 5'd5;
            8'h9e: bayes_cost = 5'd5;
            8'h9f: bayes_cost = 5'd6;
            8'ha0: bayes_cost = 5'd0;
            8'ha1: bayes_cost = 5'd1;
            8'ha2: bayes_cost = 5'd1;
            8'ha3: bayes_cost = 5'd2;
            8'ha4: bayes_cost = 5'd2;
            8'ha5: bayes_cost = 5'd2;
            8'ha6: bayes_cost = 5'd3;
            8'ha7: bayes_cost = 5'd3;
            8'ha8: bayes_cost = 5'd3;
            8'ha9: bayes_cost = 5'd4;
            8'haa: bayes_cost = 5'd4;
            8'hab: bayes_cost = 5'd4;
            8'hac: bayes_cost = 5'd5;
            8'had: bayes_cost = 5'd5;
            8'hae: bayes_cost = 5'd5;
            8'haf: bayes_cost = 5'd5;
            8'hb0: bayes_cost = 5'd0;
            8'hb1: bayes_cost = 5'd1;
            8'hb2: bayes_cost = 5'd1;
            8'hb3: bayes_cost = 5'd2;
            8'hb4: bayes_cost = 5'd2;
            8'hb5: bayes_cost = 5'd2;
            8'hb6: bayes_cost = 5'd3;
            8'hb7: bayes_cost = 5'd3;
            8'hb8: bayes_cost = 5'd3;
            8'hb9: bayes_cost = 5'd3;
            8'hba: bayes_cost = 5'd4;
            8'hbb: bayes_cost = 5'd4;
            8'hbc: bayes_cost = 5'd4;
            8'hbd: bayes_cost = 5'd4;
            8'hbe: bayes_cost = 5'd5;
            8'hbf: bayes_cost = 5'd5;
            8'hc0: bayes_cost = 5'd0;
            8'hc1: bayes_cost = 5'd1;
            8'hc2: bayes_cost = 5'd1;
            8'hc3: bayes_cost = 5'd2;
            8'hc4: bayes_cost = 5'd2;
            8'hc5: bayes_cost = 5'd2;
            8'hc6: bayes_cost = 5'd2;
            8'hc7: bayes_cost = 5'd3;
            8'hc8: bayes_cost = 5'd3;
            8'hc9: bayes_cost = 5'd3;
            8'hca: bayes_cost = 5'd4;
            8'hcb: bayes_cost = 5'd4;
            8'hcc: bayes_cost = 5'd4;
            8'hcd: bayes_cost = 5'd4;
            8'hce: bayes_cost = 5'd4;
            8'hcf: bayes_cost = 5'd5;
            8'hd0: bayes_cost = 5'd0;
            8'hd1: bayes_cost = 5'd1;
            8'hd2: bayes_cost = 5'd1;
            8'hd3: bayes_cost = 5'd1;
            8'hd4: bayes_cost = 5'd2;
            8'hd5: bayes_cost = 5'd2;
            8'hd6: bayes_cost = 5'd2;
            8'hd7: bayes_cost = 5'd3;
            8'hd8: bayes_cost = 5'd3;
            8'hd9: bayes_cost = 5'd3;
            8'hda: bayes_cost = 5'd3;
            8'hdb: bayes_cost = 5'd4;
            8'hdc: bayes_cost = 5'd4;
            8'hdd: bayes_cost = 5'd4;
            8'hde: bayes_cost = 5'd4;
            8'hdf: bayes_cost = 5'd4;
            8'he0: bayes_cost = 5'd0;
            8'he1: bayes_cost = 5'd1;
            8'he2: bayes_cost = 5'd1;
            8'he3: bayes_cost = 5'd1;
            8'he4: bayes_cost = 5'd2;
            8'he5: bayes_cost = 5'd2;
            8'he6: bayes_cost = 5'd2;
            8'he7: bayes_cost = 5'd2;
            8'he8: bayes_cost = 5'd3;
            8'he9: bayes_cost = 5'd3;
            8'hea: bayes_cost = 5'd3;
            8'heb: bayes_cost = 5'd3;
            8'hec: bayes_cost = 5'd4;
            8'hed: bayes_cost = 5'd4;
            8'hee: bayes_cost = 5'd4;
            8'hef: bayes_cost = 5'd4;
            8'hf0: bayes_cost = 5'd0;
            8'hf1: bayes_cost = 5'd1;
            8'hf2: bayes_cost = 5'd1;
            8'hf3: bayes_cost = 5'd1;
            8'hf4: bayes_cost = 5'd2;
            8'hf5: bayes_cost = 5'd2;
            8'hf6: bayes_cost = 5'd2;
            8'hf7: bayes_cost = 5'd2;
            8'hf8: bayes_cost = 5'd3;
            8'hf9: bayes_cost = 5'd3;
            8'hfa: bayes_cost = 5'd3;
            8'hfb: bayes_cost = 5'd3;
            8'hfc: bayes_cost = 5'd3;
            8'hfd: bayes_cost = 5'd4;
            8'hfe: bayes_cost = 5'd4;
            8'hff: bayes_cost = 5'd4;
            default: bayes_cost = 5'd0;
        endcase
    end
endfunction

function automatic [8:0] bayes_weight(input [4:0] x);
    begin
        case (x)
            5'h00: bayes_weight = 9'd256;
            5'h01: bayes_weight = 9'd215;
            5'h02: bayes_weight = 9'd181;
            5'h03: bayes_weight = 9'd152;
            5'h04: bayes_weight = 9'd128;
            5'h05: bayes_weight = 9'd108;
            5'h06: bayes_weight = 9'd91;
            5'h07: bayes_weight = 9'd76;
            5'h08: bayes_weight = 9'd64;
            5'h09: bayes_weight = 9'd54;
            5'h0a: bayes_weight = 9'd45;
            5'h0b: bayes_weight = 9'd38;
            5'h0c: bayes_weight = 9'd32;
            5'h0d: bayes_weight = 9'd27;
            5'h0e: bayes_weight = 9'd23;
            5'h0f: bayes_weight = 9'd19;
            5'h10: bayes_weight = 9'd16;
            5'h11: bayes_weight = 9'd13;
            5'h12: bayes_weight = 9'd11;
            5'h13: bayes_weight = 9'd10;
            5'h14: bayes_weight = 9'd8;
            5'h15: bayes_weight = 9'd7;
            5'h16: bayes_weight = 9'd6;
            5'h17: bayes_weight = 9'd5;
            5'h18: bayes_weight = 9'd4;
            5'h19: bayes_weight = 9'd3;
            5'h1a: bayes_weight = 9'd3;
            5'h1b: bayes_weight = 9'd2;
            5'h1c: bayes_weight = 9'd2;
            5'h1d: bayes_weight = 9'd2;
            5'h1e: bayes_weight = 9'd1;
            5'h1f: bayes_weight = 9'd1;
            default: bayes_weight = 9'd0;
        endcase
    end
endfunction


    function automatic [7:0] count_step(input [7:0] c, input y);
        reg [3:0] t, nt;
        begin
            t = c[7:4]; nt = c[3:0];
            if ((y && t == 4'd15) || (!y && nt == 4'd15)) begin
                t = t >> 1; nt = nt >> 1;
            end
            if (y) t = t + 4'd1;
            else nt = nt + 4'd1;
            count_step = {t,nt};
        end
    endfunction

    function automatic [1:0] sat2(input [1:0] c,input y);
        begin
            sat2 = y ? ((c == 2'd3) ? c : c+2'd1) :
                       ((c == 2'd0) ? c : c-2'd1);
        end
    endfunction

    // V7.2: same V6 LUT values, same strict score > 0 tie policy.
    // P-128 is exactly the signed interpretation of P with bit 7 flipped.
    // weight <= 256; centered is [-128,127]; each product fits signed 16 bits.
    // Explicitly extend at each level: 2,4,5 products fit 17,18,19 bits.
    function automatic signed [18:0] vote_score(input [24:0] d,input [39:0] c);
        integer j;
        reg signed [9:0] weight;
        reg signed [7:0] centered;
        reg signed [15:0] term [0:4];
        reg signed [16:0] s01, s23;
        reg signed [17:0] s0123;
        begin
            for (j=0;j<5;j=j+1) begin
                weight = $signed({1'b0,bayes_weight(d[5*j +: 5])});
                centered = $signed(bayes_prob(c[8*j +: 8]) ^ 8'h80);
                term[j] = weight * centered;
            end
            s01 = $signed({term[0][15],term[0]}) +
                  $signed({term[1][15],term[1]});
            s23 = $signed({term[2][15],term[2]}) +
                  $signed({term[3][15],term[3]});
            s0123 = $signed({s01[16],s01}) + $signed({s23[16],s23});
            vote_score = $signed({s0123[17],s0123}) +
                         $signed({{3{term[4][15]}},term[4]});
        end
    endfunction

    function automatic vote(input [24:0] d,input [39:0] c);
        begin
            vote = (vote_score(d,c) > 19'sd0);
        end
    endfunction

    // V7.4: parallel differences and one-hot minimum selection.
// Exact combinational normalization of five unsigned six-bit costs.
// Parallel 7-bit differences. The sign bits implement all comparisons;
// first minimum wins on ties (any minimum gives identical deficits).
// No extra cycle, state or changed Bayesian probability/cost LUT.
function automatic [24:0] bayes_normalize_v74(input [29:0] z_pack);
    integer i, j;
    reg [6:0] delta [0:24];
    reg [4:0] winner;
    reg [4:0] selected;
    begin
        for (i=0; i<5; i=i+1)
            for (j=0; j<5; j=j+1)
                delta[5*i+j] = {1'b0,z_pack[6*i+:6]} -
                               {1'b0,z_pack[6*j+:6]};

        // i wins iff z_i < all lower-index values and z_i <= all higher-index values.
        for (i=0; i<5; i=i+1) begin
            winner[i] = 1'b1;
            for (j=0; j<5; j=j+1) begin
                if (j<i)
                    winner[i] = winner[i] & delta[5*i+j][6];
                else if (j>i)
                    winner[i] = winner[i] & ~delta[5*j+i][6];
            end
        end

        // Only the selected minimum can contribute. Its difference is always
        // nonnegative and fits unsigned six bits. Bit 5 implies saturation.
        for (i=0; i<5; i=i+1) begin
            selected = 5'd0;
            for (j=0; j<5; j=j+1) begin
                selected = selected |
                    ({5{winner[j]}} &
                     (delta[5*i+j][5] ? 5'd31 : delta[5*i+j][4:0]));
            end
            bayes_normalize_v74[5*i+:5] = selected;
        end
    end
endfunction

    function automatic [24:0] next_deficits(input [24:0] d,input [39:0] c,input y);
        integer j;
        reg [29:0] z_pack;
        reg [7:0] pair, observed_pair;
        begin
            for (j=0;j<5;j=j+1) begin
                pair = c[8*j +: 8];
                observed_pair = y ? pair : {pair[3:0],pair[7:4]};
                z_pack[6*j +: 6] = {1'b0,d[5*j +: 5]} + {1'b0,bayes_cost(observed_pair)};
            end
            next_deficits = bayes_normalize_v74(z_pack);
        end
    endfunction

    genvar k;
    generate for (k=0;k<5;k=k+1) begin : g_counts
        assign new_counts[8*k +: 8] = count_step(u_counts[8*k +: 8],update_taken);
    end endgenerate

    wire [24:0] new_deficits = next_deficits(u_deficits,u_counts,update_taken);
    wire [BASE_BITS-1:0] qb = qw[BASE_BITS-1:0], ub = uw[BASE_BITS-1:0];
    wire bpred = base_q[{qb,1'b1}];
    wire [1:0] uctr = base_q[{ub,1'b0} +: 2];
    // V8: sample old state at the accepted request, before simultaneous
    // training updates. Hold the snapshot throughout instruction response wait.
    // The standalone math test can select the original asynchronous query.
    generate if (QUERY_PIPELINED) begin : g_query_snapshot
        reg [39:0] counts_q;
        reg [24:0] deficits_q;
        reg ok_q, hit_q, base_taken_q;
        reg [15:0] meta_q;
        always @(posedge clk or negedge rst_n) begin
            if (!rst_n) begin
                counts_q <= 0;
                deficits_q <= 0;
                ok_q <= 1'b0;
                hit_q <= 1'b0;
                base_taken_q <= 1'b0;
                meta_q <= 0;
            end else if (query_fire) begin
                counts_q <= q_counts;
                deficits_q <= q_deficits;
                ok_q <= q_ok;
                hit_q <= q_ok && qhit;
                base_taken_q <= q_ok && bpred;
                meta_q <= q_ok ? {qlocal,ghr_q} : 16'd0;
            end
        end
        assign pred_taken = ok_q && (hit_q ? vote(deficits_q,counts_q) : base_taken_q);
        assign pred_profile_hit = hit_q;
        assign pred_base_taken = base_taken_q;
        assign pred_meta = meta_q;
    end else begin : g_async_query
        wire unused_query_fire = query_fire;
        assign pred_taken = q_ok && (qhit ? vote(q_deficits,q_counts) : bpred);
        assign pred_profile_hit = q_ok && qhit;
        assign pred_base_taken = q_ok && bpred;
        assign pred_meta = q_ok ? {qlocal,ghr_q} : 16'd0;
    end endgenerate

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            valid_q <= {N{1'b0}};
            base_q <= {BN{2'b01}};
            ghr_q <= 8'd0;
        end else if (train) begin
            valid_q[ui] <= 1'b1;
            base_q[{ub,1'b0} +: 2] <= sat2(uctr,update_taken);
            ghr_q <= {ghr_q[6:0],update_taken};
        end
    end

    always @(posedge clk) begin
        if (train)
            profile[ui] <= {utag,ulocal[6:0],update_taken,new_counts[7:0],new_deficits};
    end
endmodule
`timescale 1ns/1ps
// Equal BTB policy; mode 1 full-budget Bimodal, mode 5 V5 LogGuard.
// Metadata is sampled when the fetch request actually fires, not on query alone.
module rv32i_branch_predictor_bayes #(
    parameter integer MODE=5, INDEX_BITS=7, BTB_INDEX_BITS=6
)(
    input wire clk, rst_n, query_valid, query_fire,
    input wire [31:0] query_pc,
    output wire pred_btb_hit, pred_direction_taken, pred_taken,
    output wire [31:0] pred_next_pc,
    output wire [15:0] pred_meta,
    input wire update_valid,
    input wire [31:0] update_pc,
    input wire update_conditional, update_taken,
    input wire [31:0] update_target,
    input wire [15:0] update_meta
);
    localparam integer BTB_ENTRIES=1<<BTB_INDEX_BITS;
    localparam integer BTB_TAG_BITS=30-BTB_INDEX_BITS;
    wire q_ok=rst_n && query_valid && query_pc[1:0]==0;
    wire u_ok=rst_n && update_valid && update_pc[1:0]==0;
    wire train=u_ok && update_conditional;
    wire raw_direction;
    generate if (MODE==1) begin : g_bimodal
        wire [15:0] unused_meta=update_meta;
        wire unused_query_fire=query_fire;
        assign pred_meta=16'd0;
        rv32i_bayes_bimodal_ref #(.INDEX_BITS(INDEX_BITS)) u_dir (
            .clk(clk),.rst_n(rst_n),.query_valid(q_ok),.query_pc(query_pc),
            .pred_taken(raw_direction),.update_valid(train),
            .update_pc(update_pc),.update_taken(update_taken));
    end else begin : g_logguard
        wire unused_profile_hit, unused_base_taken;
        rv32i_bayes_logguard #(.INDEX_BITS(INDEX_BITS),.BASE_EXTRA(2),.QUERY_PIPELINED(1'b1)) u_dir (
            .clk(clk),.rst_n(rst_n),.query_valid(q_ok),.query_pc(query_pc),
            .query_fire(query_fire),
            .pred_taken(raw_direction),.pred_profile_hit(unused_profile_hit),
            .pred_base_taken(unused_base_taken),.pred_meta(pred_meta),
            .update_valid(train),.update_pc(update_pc),.update_taken(update_taken),
            .update_meta(update_meta));
    end endgenerate

    // Identical direct-mapped full-tag BTB policy in both modes.
    reg [BTB_ENTRIES-1:0] btb_valid_q;
    reg [BTB_TAG_BITS-1:0] btb_tag [0:BTB_ENTRIES-1];
    reg [31:0] btb_target [0:BTB_ENTRIES-1];
    reg btb_cond [0:BTB_ENTRIES-1];
    wire [BTB_INDEX_BITS-1:0] qi=query_pc[BTB_INDEX_BITS+1:2];
    wire [BTB_INDEX_BITS-1:0] ui=update_pc[BTB_INDEX_BITS+1:2];
    wire [BTB_TAG_BITS-1:0] qt=query_pc[31:BTB_INDEX_BITS+2];
    wire [BTB_TAG_BITS-1:0] ut=update_pc[31:BTB_INDEX_BITS+2];
    wire install=u_ok && (update_conditional || update_taken) && update_target[1:0]==0;
    wire btb_hit = q_ok && btb_valid_q[qi] && (btb_tag[qi]==qt);
    generate if (MODE!=1) begin : g_btb_snapshot
        reg hit_q, cond_q;
        reg [31:0] target_q, fallthrough_q;
        always @(posedge clk or negedge rst_n) begin
            if (!rst_n) begin
                hit_q <= 1'b0;
                cond_q <= 1'b0;
                target_q <= 0;
                fallthrough_q <= 32'd4;
            end else if (query_fire) begin
                hit_q <= btb_hit;
                cond_q <= btb_cond[qi];
                target_q <= btb_target[qi];
                fallthrough_q <= query_pc+32'd4;
            end
        end
        assign pred_direction_taken = raw_direction;
        assign pred_btb_hit = hit_q;
        assign pred_taken = hit_q && (!cond_q || pred_direction_taken);
        assign pred_next_pc = pred_taken ? target_q : fallthrough_q;
    end else begin : g_async_btb
        assign pred_direction_taken=q_ok && raw_direction;
        assign pred_btb_hit=btb_hit;
        assign pred_taken=pred_btb_hit && (!btb_cond[qi] || pred_direction_taken);
        assign pred_next_pc=pred_taken ? btb_target[qi] : query_pc+32'd4;
    end endgenerate
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) btb_valid_q<=0;
        else if (install) btb_valid_q[ui]<=1'b1;
    end
    always @(posedge clk) begin
        if (install) begin
            btb_tag[ui]<=ut;
            btb_target[ui]<=update_target;
            btb_cond[ui]<=update_conditional;
        end
    end
endmodule
`timescale 1ns/1ps
// One-outstanding instruction fetch, separated request/response channels.
// Protocol:
//   request accepted when req_valid && req_ready at a rising clock edge;
//   a response cannot be returned in the same cycle as its request handshake;
//   exactly one response is eventually returned per accepted request;
//   request fields remain stable until their handshake completes;
//   response fields remain stable while rsp_valid && !rsp_ready.
// Redirect never cancels an accepted request. Old response is drained and dropped.
module rv32i_fetch_bpu #(
    parameter [31:0] RESET_PC = 32'h0000_0000,
    parameter integer PHT_INDEX_BITS = 8,
    parameter PRED_PIPELINED = 1'b0
)(
    input  wire        clk,
    input  wire        rst_n,
    // Request channel -> instruction memory
    output wire        i_req_valid,
    input  wire        i_req_ready,
    output wire [31:0] i_req_addr,
    // Response channel <- instruction memory
    input  wire        i_rsp_valid,
    output wire        i_rsp_ready,
    input  wire [31:0] i_rsp_data,
    input  wire        i_rsp_err,
    // Output to the following pipeline stage
    output wire        fetch_valid,
    input  wire        fetch_ready,
    output wire [31:0] fetch_pc,
    output wire [31:0] fetch_instr,
    output wire        fetch_error,
    // Async: sample prediction on req handshake.
    // Pipelined: predictor snapshots state on req handshake and holds result
    // through response handshake. Earliest response is the following edge.
    input  wire [31:0] predict_next_pc,
    input  wire [PHT_INDEX_BITS-1:0] predict_index,
    input  wire predict_taken, predict_direction, predict_hit,
    output wire [31:0] fetch_pred_next_pc,
    output wire [PHT_INDEX_BITS-1:0] fetch_pred_index,
    output wire fetch_pred_taken, fetch_pred_direction, fetch_pred_hit,
    // EX-stage redirect; has priority over consuming a buffered instruction
    input  wire        redirect_valid,
    input  wire [31:0] redirect_pc
);
    localparam [1:0] S_REQ   = 2'd0;
    localparam [1:0] S_WAIT  = 2'd1;
    localparam [1:0] S_HOLD  = 2'd2;
    localparam [1:0] S_DRAIN = 2'd3;

    reg [1:0]  state;
    reg [31:0] req_pc;
    reg [31:0] inflight_pc;
    reg [31:0] held_pc;
    reg [31:0] held_instr;
    reg        held_error;
    reg [31:0] inflight_pred_next, held_pred_next;
    reg [PHT_INDEX_BITS-1:0] inflight_pred_index, held_pred_index;
    reg [2:0] inflight_pred_flags, held_pred_flags;
    reg        redirect_pending;
    reg [31:0] redirect_saved_pc;

    assign i_req_valid = rst_n && (state == S_REQ);
    assign i_req_addr  = req_pc;
    assign i_rsp_ready = rst_n && ((state == S_WAIT) || (state == S_DRAIN));

    // Kill a buffered wrong-path instruction immediately on redirect.
    assign fetch_valid = rst_n && (state == S_HOLD) && !redirect_valid;
    assign fetch_pc    = held_pc;
    assign fetch_instr = held_instr;
    assign fetch_error = held_error;
    assign fetch_pred_next_pc = held_pred_next;
    assign fetch_pred_index = held_pred_index;
    assign {fetch_pred_taken,fetch_pred_direction,fetch_pred_hit} = held_pred_flags;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_REQ;
            req_pc <= RESET_PC;
            inflight_pc <= RESET_PC;
            held_pc <= RESET_PC;
            held_instr <= 32'h0000_0013;
            held_error <= 1'b0;
            inflight_pred_next <= RESET_PC + 32'd4;
            held_pred_next <= RESET_PC + 32'd4;
            inflight_pred_index <= 0; held_pred_index <= 0;
            inflight_pred_flags <= 0; held_pred_flags <= 0;
            redirect_pending <= 1'b0;
            redirect_saved_pc <= RESET_PC;
        end else begin
            case (state)
                S_REQ: begin
                    // A pending request cannot be retracted: hold its address
                    // until accepted, even if a redirect is signaled.
                    if (redirect_valid) begin
                        redirect_pending <= 1'b1;
                        redirect_saved_pc <= redirect_pc;
                    end
                    if (i_req_ready) begin
                        inflight_pc <= req_pc;
                        // Prediction can change while blocked; only this
                        // sampled metadata belongs to the accepted request.
                        if (!PRED_PIPELINED) begin
                            inflight_pred_next <= predict_next_pc;
                            inflight_pred_index <= predict_index;
                            inflight_pred_flags <= {predict_taken,predict_direction,predict_hit};
                        end
                        if (redirect_pending || redirect_valid)
                            state <= S_DRAIN;
                        else
                            state <= S_WAIT;
                    end
                end

                S_WAIT: begin
                    if (redirect_valid) begin
                        // Response accepted in this cycle can be dropped now.
                        if (i_rsp_valid) begin
                            req_pc <= redirect_pc;
                            redirect_pending <= 1'b0;
                            state <= S_REQ;
                        end else begin
                            redirect_pending <= 1'b1;
                            redirect_saved_pc <= redirect_pc;
                            state <= S_DRAIN;
                        end
                    end else if (i_rsp_valid) begin
                        held_pc <= inflight_pc;
                        held_instr <= i_rsp_data;
                        held_error <= i_rsp_err;
                        held_pred_next <= PRED_PIPELINED ? predict_next_pc : inflight_pred_next;
                        held_pred_index <= PRED_PIPELINED ? predict_index : inflight_pred_index;
                        held_pred_flags <= PRED_PIPELINED ?
                            {predict_taken,predict_direction,predict_hit} : inflight_pred_flags;
                        state <= S_HOLD;
                    end
                end

                S_DRAIN: begin
                    if (redirect_valid)
                        redirect_saved_pc <= redirect_pc;
                    if (i_rsp_valid) begin
                        // Old, already-accepted response is consumed but not
                        // delivered to the pipeline.
                        req_pc <= redirect_valid ? redirect_pc : redirect_saved_pc;
                        redirect_pending <= 1'b0;
                        state <= S_REQ;
                    end
                end

                S_HOLD: begin
                    if (redirect_valid) begin
                        req_pc <= redirect_pc;
                        redirect_pending <= 1'b0;
                        state <= S_REQ;
                    end else if (fetch_ready) begin
                        req_pc <= held_pred_next;
                        state <= S_REQ;
                    end
                end
                default: state <= S_REQ;
            endcase
        end
    end
endmodule
`timescale 1ns/1ps
// RV32I in-order five-stage core, external independent valid/ready I/D buses.
// CSR instructions execute on a serialized commit path after draining older stages.
// Precise synchronous traps, MRET, and level-sensitive machine IRQs.
// Memories and adapters are external to this core.
module rv32i_core_bayes #(
    parameter [31:0] RESET_PC = 32'h00000000,
    parameter integer TRACE_ENABLE = 1,
    parameter integer BPU_MODE = 1,
    parameter integer BAYES_INDEX_BITS = 1,
    parameter integer BTB_INDEX_BITS = 4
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
