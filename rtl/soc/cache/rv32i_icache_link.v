`timescale 1ns/1ps
// Static cache enable: disabled mode is a combinational protocol-preserving wire.
module rv32i_icache_link #(
    parameter integer ENABLE = 1,
    parameter integer INDEX_BITS = 6,
    parameter [31:0] CACHEABLE_BASE = 32'h0000_0000,
    parameter [31:0] CACHEABLE_LAST = 32'h0000_0fff
)(
    input wire clk, rst_n,
    input wire cpu_req_valid, output wire cpu_req_ready,
    input wire [31:0] cpu_req_addr,
    output wire cpu_rsp_valid, input wire cpu_rsp_ready,
    output wire [31:0] cpu_rsp_data, output wire cpu_rsp_err,
    output wire mem_req_valid, input wire mem_req_ready,
    output wire [31:0] mem_req_addr,
    input wire mem_rsp_valid, output wire mem_rsp_ready,
    input wire [31:0] mem_rsp_data, input wire mem_rsp_err,
    output wire dbg_hit, dbg_miss, dbg_bypass, dbg_fill_commit, dbg_fill_abort
);
    generate
        if (ENABLE != 0) begin : g_cache
            rv32i_icache #(.INDEX_BITS(INDEX_BITS), .CACHEABLE_BASE(CACHEABLE_BASE),
                .CACHEABLE_LAST(CACHEABLE_LAST)) u_icache (
                .clk(clk), .rst_n(rst_n),
                .cpu_req_valid(cpu_req_valid), .cpu_req_ready(cpu_req_ready),
                .cpu_req_addr(cpu_req_addr), .cpu_rsp_valid(cpu_rsp_valid),
                .cpu_rsp_ready(cpu_rsp_ready), .cpu_rsp_data(cpu_rsp_data),
                .cpu_rsp_err(cpu_rsp_err),
                .mem_req_valid(mem_req_valid), .mem_req_ready(mem_req_ready),
                .mem_req_addr(mem_req_addr), .mem_rsp_valid(mem_rsp_valid),
                .mem_rsp_ready(mem_rsp_ready), .mem_rsp_data(mem_rsp_data),
                .mem_rsp_err(mem_rsp_err), .dbg_hit(dbg_hit), .dbg_miss(dbg_miss),
                .dbg_bypass(dbg_bypass), .dbg_fill_commit(dbg_fill_commit),
                .dbg_fill_abort(dbg_fill_abort)
            );
        end else begin : g_direct
            wire _unused_clk = clk;
            // Constants consumed here only to avoid unused-parameter lint.
            wire [95:0] _unused_cfg = {INDEX_BITS, CACHEABLE_BASE, CACHEABLE_LAST};
            assign mem_req_valid = cpu_req_valid;
            assign cpu_req_ready = mem_req_ready;
            assign mem_req_addr = cpu_req_addr;
            assign cpu_rsp_valid = mem_rsp_valid;
            assign mem_rsp_ready = cpu_rsp_ready;
            assign cpu_rsp_data = mem_rsp_data;
            assign cpu_rsp_err = mem_rsp_err;
            assign dbg_hit = 1'b0;
            assign dbg_miss = 1'b0;
            assign dbg_bypass = rst_n && cpu_req_valid && cpu_req_ready;
            assign dbg_fill_commit = 1'b0;
            assign dbg_fill_abort = 1'b0;
        end
    endgenerate
endmodule
