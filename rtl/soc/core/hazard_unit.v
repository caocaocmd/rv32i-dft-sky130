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
