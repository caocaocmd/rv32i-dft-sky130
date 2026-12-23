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

    `include "rv32i_bayes_lut.vh"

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
    `include "rv32i_bayes_norm_v74.vh"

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
