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
