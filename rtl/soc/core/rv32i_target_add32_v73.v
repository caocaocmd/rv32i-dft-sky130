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
