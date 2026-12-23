`timescale 1ns/1ps
// Blocking direct-mapped data cache. Read allocate, write-through/no-write-allocate.
// Each accepted CPU operation returns exactly one registered response.
// Writes change cached bytes only on successful downstream response.
// Cacheable region must be private, idempotent RAM. No snooping or FENCE support.
module rv32i_dcache #(
    parameter integer INDEX_BITS = 6,
    parameter [31:0] CACHEABLE_BASE = 32'h0000_0000,
    parameter [31:0] CACHEABLE_LAST = 32'h0000_0fff
)(
    input wire clk, rst_n,
    input wire cpu_req_valid,
    output wire cpu_req_ready,
    input wire [31:0] cpu_req_addr,
    input wire cpu_req_write,
    input wire [31:0] cpu_req_wdata,
    input wire [3:0] cpu_req_wstrb,
    output wire cpu_rsp_valid,
    input wire cpu_rsp_ready,
    output wire [31:0] cpu_rsp_rdata,
    output wire cpu_rsp_err,
    output wire mem_req_valid,
    input wire mem_req_ready,
    output wire [31:0] mem_req_addr,
    output wire mem_req_write,
    output wire [31:0] mem_req_wdata,
    output wire [3:0] mem_req_wstrb,
    input wire mem_rsp_valid,
    output wire mem_rsp_ready,
    input wire [31:0] mem_rsp_rdata,
    input wire mem_rsp_err,
    output wire dbg_load_hit, dbg_load_miss, dbg_store_hit, dbg_store_miss,
    output wire dbg_bypass, dbg_fill_commit, dbg_fill_abort, dbg_store_update
);
    localparam integer LINES = 1 << INDEX_BITS;
    localparam integer TAG_BITS = 28 - INDEX_BITS;
    localparam [1:0] S_IDLE=2'd0, S_SEND=2'd1, S_WAIT=2'd2, S_RESP=2'd3;
    reg [LINES-1:0] valid_q;
    reg [TAG_BITS-1:0] tag_mem [0:LINES-1];
    reg [127:0] data_mem [0:LINES-1];

    reg [1:0] state, beat_q;
    reg [31:0] addr_q, wdata_q, rdata_q;
    reg [3:0] wstrb_q;
    reg write_q, refill_q, store_hit_q, err_q;
    reg [127:0] fill_q;

    wire [INDEX_BITS-1:0] idx = cpu_req_addr[4+:INDEX_BITS];
    wire [TAG_BITS-1:0] tag = cpu_req_addr[31:4+INDEX_BITS];
    wire base_ok, last_ok;
    generate
        if (CACHEABLE_BASE == 32'h0000_0000) begin : g_base_zero
            assign base_ok = 1'b1;
        end else begin : g_base_compare
            assign base_ok = {cpu_req_addr[31:4],4'b0000} >= CACHEABLE_BASE;
        end
        if (CACHEABLE_LAST == 32'hffff_ffff) begin : g_last_full
            assign last_ok = 1'b1;
        end else begin : g_last_compare
            assign last_ok = {cpu_req_addr[31:4],4'b1111} <= CACHEABLE_LAST;
        end
    endgenerate
    wire cacheable = cpu_req_addr[1:0]==2'b00 && base_ok && last_ok;
    wire hit = cacheable && valid_q[idx] && tag_mem[idx]==tag;
    wire [127:0] query_line = data_mem[idx];
    wire [INDEX_BITS-1:0] saved_idx=addr_q[4+:INDEX_BITS];
    wire [TAG_BITS-1:0] saved_tag=addr_q[31:4+INDEX_BITS];
    wire [1:0] refill_word=addr_q[3:2]+beat_q;

    function [31:0] select_word;
        input [127:0] line;
        input [1:0] off;
        begin
            case(off)
                2'd0:select_word=line[31:0];
                2'd1:select_word=line[63:32];
                2'd2:select_word=line[95:64];
                default:select_word=line[127:96];
            endcase
        end
    endfunction
    function [127:0] replace_word;
        input [127:0] line;
        input [1:0] off;
        input [31:0] word_data;
        begin
            replace_word=line;
            case(off)
                2'd0:replace_word[31:0]=word_data;
                2'd1:replace_word[63:32]=word_data;
                2'd2:replace_word[95:64]=word_data;
                default:replace_word[127:96]=word_data;
            endcase
        end
    endfunction
    function [31:0] merge_bytes;
        input [31:0] old_data,new_data;
        input [3:0] strb;
        integer i;
        begin
            merge_bytes=old_data;
            for(i=0;i<4;i=i+1)
                if(strb[i]) merge_bytes[8*i+:8]=new_data[8*i+:8];
        end
    endfunction
    wire [127:0] fill_next=replace_word(fill_q,refill_word,mem_rsp_rdata);
    wire [127:0] store_line=data_mem[saved_idx];
    wire [31:0] store_old=select_word(store_line,addr_q[3:2]);
    wire [127:0] store_next=replace_word(store_line,addr_q[3:2],
                                          merge_bytes(store_old,wdata_q,wstrb_q));

    assign cpu_req_ready=rst_n && state==S_IDLE;
    assign cpu_rsp_valid=rst_n && state==S_RESP;
    assign cpu_rsp_rdata=rdata_q;
    assign cpu_rsp_err=err_q;
    assign mem_req_valid=rst_n && state==S_SEND;
    assign mem_req_addr=refill_q ? {addr_q[31:4],refill_word,2'b00}:addr_q;
    assign mem_req_write=write_q;
    assign mem_req_wdata=write_q ? wdata_q:32'd0;
    assign mem_req_wstrb=write_q ? wstrb_q:4'd0;
    assign mem_rsp_ready=rst_n && state==S_WAIT;
    wire ca=cpu_req_valid && cpu_req_ready;
    wire ma=mem_rsp_valid && mem_rsp_ready;
    assign dbg_load_hit=ca && !cpu_req_write && hit;
    assign dbg_load_miss=ca && !cpu_req_write && cacheable && !hit;
    assign dbg_store_hit=ca && cpu_req_write && hit;
    assign dbg_store_miss=ca && cpu_req_write && cacheable && !hit;
    assign dbg_bypass=ca && !cacheable;
    assign dbg_fill_commit=ma && refill_q && !mem_rsp_err && beat_q==2'd3;
    assign dbg_fill_abort=ma && refill_q && mem_rsp_err;
    assign dbg_store_update=ma && write_q && store_hit_q && !mem_rsp_err && |wstrb_q;

    // No reset on data/tag arrays. At most one write each cycle.
    always @(posedge clk) begin
        if(dbg_fill_commit) begin
            data_mem[saved_idx]<=fill_next;
            tag_mem[saved_idx]<=saved_tag;
        end else if(dbg_store_update) begin
            data_mem[saved_idx]<=store_next;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            state<=S_IDLE; valid_q<={LINES{1'b0}};
            addr_q<=0; wdata_q<=0; wstrb_q<=0; write_q<=0;
            refill_q<=0; store_hit_q<=0; beat_q<=0; fill_q<=0;
            rdata_q<=0; err_q<=0;
        end else begin
            case(state)
                S_IDLE: if(ca) begin
                    err_q<=0;
                    if(!cpu_req_write && hit) begin
                        rdata_q<=select_word(query_line,cpu_req_addr[3:2]);
                        state<=S_RESP;
                    end else begin
                        addr_q<=cpu_req_addr; wdata_q<=cpu_req_wdata; wstrb_q<=cpu_req_wstrb;
                        write_q<=cpu_req_write; refill_q<=!cpu_req_write && cacheable;
                        store_hit_q<=cpu_req_write && hit; beat_q<=0; fill_q<=0;
                        state<=S_SEND;
                    end
                end
                S_SEND: if(mem_req_ready) state<=S_WAIT;
                S_WAIT: if(ma) begin
                    if(!refill_q) begin
                        // Store or uncached load: forward original completion.
                        rdata_q<=mem_rsp_rdata; err_q<=mem_rsp_err;
                        state<=S_RESP;
                    end else if(mem_rsp_err) begin
                        // Demand-first fill: propagate only demand-word fault.
                        // Preserve original victim when ANY refill beat faults.
                        if(beat_q==0) begin rdata_q<=mem_rsp_rdata; err_q<=1; end
                        state<=S_RESP;
                    end else begin
                        if(beat_q==0) rdata_q<=mem_rsp_rdata;
                        fill_q<=fill_next;
                        if(beat_q==2'd3) begin valid_q[saved_idx]<=1; state<=S_RESP; end
                        else begin beat_q<=beat_q+2'd1; state<=S_SEND; end
                    end
                end
                S_RESP: if(cpu_rsp_ready) state<=S_IDLE;
                default:state<=S_IDLE;
            endcase
        end
    end
endmodule
