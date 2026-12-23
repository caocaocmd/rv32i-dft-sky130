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
