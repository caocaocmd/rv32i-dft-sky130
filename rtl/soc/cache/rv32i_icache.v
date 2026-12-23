`timescale 1ns/1ps
// Blocking, read-only, directly mapped instruction cache.
// One outstanding CPU read and one outstanding downstream read.
// Both interfaces use the existing V8 valid/ready contract: an accepted
// request has exactly one response, never in the request handshake cycle.
// Memory must be idempotent and immutable in the cacheable region.
// Reset is shared with downstream memory and cancels outstanding reads.
module rv32i_icache #(
    parameter integer INDEX_BITS = 6,
    parameter [31:0] CACHEABLE_BASE = 32'h0000_0000,
    parameter [31:0] CACHEABLE_LAST = 32'h0000_0fff
)(
    input  wire        clk,
    input  wire        rst_n,
    // CPU / fetch unit.
    input  wire        cpu_req_valid,
    output wire        cpu_req_ready,
    input  wire [31:0] cpu_req_addr,
    output wire        cpu_rsp_valid,
    input  wire        cpu_rsp_ready,
    output wire [31:0] cpu_rsp_data,
    output wire        cpu_rsp_err,
    // External instruction memory.
    output wire        mem_req_valid,
    input  wire        mem_req_ready,
    output wire [31:0] mem_req_addr,
    input  wire        mem_rsp_valid,
    output wire        mem_rsp_ready,
    input  wire [31:0] mem_rsp_data,
    input  wire        mem_rsp_err,
    // One-cycle event signals; count externally if desired.
    output wire        dbg_hit,
    output wire        dbg_miss,
    output wire        dbg_bypass,
    output wire        dbg_fill_commit,
    output wire        dbg_fill_abort
);
    localparam integer LINES = 1 << INDEX_BITS;
    localparam integer TAG_BITS = 28 - INDEX_BITS;
    localparam [1:0] S_IDLE = 2'd0, S_SEND = 2'd1,
                     S_WAIT = 2'd2, S_RESP = 2'd3;

    // 16 bytes/line, four 32-bit words. Only valid bits reset.
    // Old line is retained until a complete successful replacement.
    reg [LINES-1:0] valid_q;
    reg [TAG_BITS-1:0] tag_mem [0:LINES-1];
    reg [127:0] data_mem [0:LINES-1];

    reg [1:0] state;
    reg [31:0] saved_addr;
    reg saved_cacheable;
    reg [1:0] beat_count;
    reg [127:0] fill_buf;
    reg [31:0] rsp_data_q;
    reg rsp_err_q;

    wire [INDEX_BITS-1:0] query_index = cpu_req_addr[4 +: INDEX_BITS];
    wire [TAG_BITS-1:0] query_tag = cpu_req_addr[31:4+INDEX_BITS];
    wire query_base_ok;
    wire query_last_ok;

    generate
        if (CACHEABLE_BASE == 32'h0000_0000) begin : g_base_zero
            assign query_base_ok = 1'b1;
        end else begin : g_base_compare
            assign query_base_ok =
                ({cpu_req_addr[31:4], 4'b0000} >= CACHEABLE_BASE);
        end

        if (CACHEABLE_LAST == 32'hffff_ffff) begin : g_last_full
            assign query_last_ok = 1'b1;
        end else begin : g_last_compare
            assign query_last_ok =
                ({cpu_req_addr[31:4], 4'b1111} <= CACHEABLE_LAST);
        end
    endgenerate
    // Never read neighboring words outside the designated safe ROM region.
    // Unaligned requests are forwarded unchanged to the existing memory.
    wire query_cacheable = (cpu_req_addr[1:0] == 2'b00) &&
                           query_base_ok &&
                           query_last_ok;
    wire query_hit = query_cacheable && valid_q[query_index] &&
                     (tag_mem[query_index] == query_tag);
    wire [127:0] query_line = data_mem[query_index];

    wire [INDEX_BITS-1:0] saved_index = saved_addr[4 +: INDEX_BITS];
    wire [TAG_BITS-1:0] saved_tag = saved_addr[31:4+INDEX_BITS];
    // 2-bit wraparound: demand word first, then remaining three words.
    wire [1:0] refill_word = saved_addr[3:2] + beat_count;
    reg [127:0] fill_next;
    always @* begin
        fill_next = fill_buf;
        case (refill_word)
            2'd0: fill_next[31:0]   = mem_rsp_data;
            2'd1: fill_next[63:32]  = mem_rsp_data;
            2'd2: fill_next[95:64]  = mem_rsp_data;
            2'd3: fill_next[127:96] = mem_rsp_data;
            default: fill_next = fill_buf;
        endcase
    end

    function [31:0] select_word;
        input [127:0] line;
        input [1:0] word_index;
        begin
            case (word_index)
                2'd0: select_word = line[31:0];
                2'd1: select_word = line[63:32];
                2'd2: select_word = line[95:64];
                2'd3: select_word = line[127:96];
                default: select_word = 32'd0;
            endcase
        end
    endfunction

    assign cpu_req_ready = rst_n && (state == S_IDLE);
    assign cpu_rsp_valid = rst_n && (state == S_RESP);
    assign cpu_rsp_data  = rsp_data_q;
    assign cpu_rsp_err   = rsp_err_q;
    assign mem_req_valid = rst_n && (state == S_SEND);
    assign mem_req_addr  = saved_cacheable ?
                           {saved_addr[31:4], refill_word, 2'b00} : saved_addr;
    assign mem_rsp_ready = rst_n && (state == S_WAIT);
    wire cpu_accept = cpu_req_valid && cpu_req_ready;
    wire mem_accept = mem_rsp_valid && mem_rsp_ready;
    assign dbg_hit = cpu_accept && query_hit;
    assign dbg_miss = cpu_accept && query_cacheable && !query_hit;
    assign dbg_bypass = cpu_accept && !query_cacheable;
    assign dbg_fill_commit = mem_accept && saved_cacheable &&
                             !mem_rsp_err && (beat_count == 2'd3);
    assign dbg_fill_abort = mem_accept && saved_cacheable && mem_rsp_err;

    // Separate no-reset memory write process, suitable for synthesis inference.
    always @(posedge clk) begin
        if (dbg_fill_commit) begin
            data_mem[saved_index] <= fill_next;
            tag_mem[saved_index] <= saved_tag;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_IDLE;
            valid_q <= {LINES{1'b0}};
            saved_addr <= 0;
            saved_cacheable <= 0;
            beat_count <= 0;
            fill_buf <= 0;
            rsp_data_q <= 0;
            rsp_err_q <= 0;
        end else begin
            case (state)
                S_IDLE: if (cpu_accept) begin
                    if (query_hit) begin
                        rsp_data_q <= select_word(query_line, cpu_req_addr[3:2]);
                        rsp_err_q <= 1'b0;
                        state <= S_RESP;
                    end else begin
                        saved_addr <= cpu_req_addr;
                        saved_cacheable <= query_cacheable;
                        beat_count <= 0;
                        fill_buf <= 0;
                        rsp_err_q <= 0;
                        state <= S_SEND;
                    end
                end
                S_SEND: if (mem_req_ready) state <= S_WAIT;
                S_WAIT: if (mem_accept) begin
                    if (!saved_cacheable) begin
                        // Non-cacheable / unaligned: exactly one read.
                        rsp_data_q <= mem_rsp_data;
                        rsp_err_q <= mem_rsp_err;
                        state <= S_RESP;
                    end else if (mem_rsp_err) begin
                        // Demand fault propagates. Other word faults only
                        // abort allocation; earlier successful demand data
                        // remains the correct CPU response.
                        if (beat_count == 0) begin
                            rsp_data_q <= mem_rsp_data;
                            rsp_err_q <= 1'b1;
                        end
                        state <= S_RESP;
                    end else begin
                        if (beat_count == 0) rsp_data_q <= mem_rsp_data;
                        fill_buf <= fill_next;
                        if (beat_count == 2'd3) begin
                            valid_q[saved_index] <= 1'b1;
                            state <= S_RESP;
                        end else begin
                            beat_count <= beat_count + 2'd1;
                            state <= S_SEND;
                        end
                    end
                end
                S_RESP: if (cpu_rsp_ready) state <= S_IDLE;
                default: state <= S_IDLE;
            endcase
        end
    end
endmodule
