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
