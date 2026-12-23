`timescale 1ns/1ps
// Area/timing wrapper: only functional I/D bus and IRQ ports are exposed.
// The tested core is unchanged. RVFI is disabled only for synthesis. Cache ranges match Stage4 workload RAM sizes.
module rv32i_core_bayes_cache_ppa #(
    parameter integer BPU_MODE=5,
    parameter integer BAYES_INDEX_BITS=7,
    parameter integer BTB_INDEX_BITS=6,
    parameter integer ICACHE_ENABLE=1,
    parameter integer DCACHE_ENABLE=1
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
    input  wire        d_rsp_err
);
    rv32i_core_bayes_cache #(
        .TRACE_ENABLE(0), .BPU_MODE(BPU_MODE),
        .BAYES_INDEX_BITS(BAYES_INDEX_BITS), .BTB_INDEX_BITS(BTB_INDEX_BITS),
        .ICACHE_ENABLE(ICACHE_ENABLE), .ICACHE_INDEX_BITS(6),
        .DCACHE_ENABLE(DCACHE_ENABLE), .DCACHE_INDEX_BITS(6),
        .CACHEABLE_BASE(32'h0), .CACHEABLE_LAST(32'h00001fff),
        .DCACHE_BASE(32'h0), .DCACHE_LAST(32'h00000fff)
    ) u_core (
        .clk(clk),
        .rst_n(rst_n),
        .irq_software(irq_software),
        .irq_timer(irq_timer),
        .irq_external(irq_external),
        .i_req_valid(i_req_valid),
        .i_req_ready(i_req_ready),
        .i_req_addr(i_req_addr),
        .i_rsp_valid(i_rsp_valid),
        .i_rsp_ready(i_rsp_ready),
        .i_rsp_data(i_rsp_data),
        .i_rsp_err(i_rsp_err),
        .d_req_valid(d_req_valid),
        .d_req_ready(d_req_ready),
        .d_req_addr(d_req_addr),
        .d_req_write(d_req_write),
        .d_req_wdata(d_req_wdata),
        .d_req_wstrb(d_req_wstrb),
        .d_rsp_valid(d_rsp_valid),
        .d_rsp_ready(d_rsp_ready),
        .d_rsp_rdata(d_rsp_rdata),
        .d_rsp_err(d_rsp_err)
    );
endmodule
