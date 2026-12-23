`timescale 1ns/1ps
// Stage4 functional SoC. No changes to frozen V8/Cache RTL.
// gpio_in must already be synchronous to clk (board wrapper sync comes later).
module rv32i_soc_stage4 #(
    parameter ROM_HEX = "firmware/stage5_o2_firmware.hex",
    parameter integer ICACHE_ENABLE=1, DCACHE_ENABLE=1,
    parameter integer TRACE_ENABLE=0,
    parameter integer UART_CLKS_PER_BIT=825
)(
    input wire clk, rst_n,
    input wire [31:0] gpio_in,
    output wire [31:0] gpio_out,
    input wire uart_rx, output wire uart_tx
);
    wire i_req_valid, i_req_ready, i_rsp_valid, i_rsp_ready, i_rsp_err;
    wire [31:0] i_req_addr, i_rsp_data;
    wire d_req_valid, d_req_ready, d_req_write, d_rsp_valid, d_rsp_ready, d_rsp_err;
    wire [31:0] d_req_addr, d_req_wdata, d_rsp_rdata;
    wire [3:0] d_req_wstrb;
    wire irq_timer,irq_external;
    // Intentional unconnected debug outputs; testbench observes them hierarchically.
    /* verilator lint_off PINMISSING */
    rv32i_core_bayes_cache #(
        .RESET_PC(32'h0), .TRACE_ENABLE(TRACE_ENABLE), .BPU_MODE(5),
        .BAYES_INDEX_BITS(7), .BTB_INDEX_BITS(6),
        .ICACHE_ENABLE(ICACHE_ENABLE), .ICACHE_INDEX_BITS(6),
        .DCACHE_ENABLE(DCACHE_ENABLE), .DCACHE_INDEX_BITS(6),
        .CACHEABLE_BASE(32'h0), .CACHEABLE_LAST(32'h00001fff),
        .DCACHE_BASE(32'h10000000), .DCACHE_LAST(32'h10000fff)
    ) u_cpu (
        .clk(clk), .rst_n(rst_n),
        .irq_software(1'b0), .irq_timer(irq_timer), .irq_external(irq_external),
        .i_req_valid(i_req_valid), .i_req_ready(i_req_ready), .i_req_addr(i_req_addr),
        .i_rsp_valid(i_rsp_valid), .i_rsp_ready(i_rsp_ready), .i_rsp_data(i_rsp_data), .i_rsp_err(i_rsp_err),
        .d_req_valid(d_req_valid), .d_req_ready(d_req_ready), .d_req_addr(d_req_addr),
        .d_req_write(d_req_write), .d_req_wdata(d_req_wdata), .d_req_wstrb(d_req_wstrb),
        .d_rsp_valid(d_rsp_valid), .d_rsp_ready(d_rsp_ready), .d_rsp_rdata(d_rsp_rdata), .d_rsp_err(d_rsp_err)
    );
    /* verilator lint_on PINMISSING */
    rv32i_soc_bus_irq #(.ROM_HEX(ROM_HEX),.UART_CLKS_PER_BIT(UART_CLKS_PER_BIT)) u_bus (
        .clk(clk), .rst_n(rst_n),
        .i_req_valid(i_req_valid), .i_req_ready(i_req_ready), .i_req_addr(i_req_addr),
        .i_rsp_valid(i_rsp_valid), .i_rsp_ready(i_rsp_ready), .i_rsp_data(i_rsp_data), .i_rsp_err(i_rsp_err),
        .d_req_valid(d_req_valid), .d_req_ready(d_req_ready), .d_req_addr(d_req_addr),
        .d_req_write(d_req_write), .d_req_wdata(d_req_wdata), .d_req_wstrb(d_req_wstrb),
        .d_rsp_valid(d_rsp_valid), .d_rsp_ready(d_rsp_ready), .d_rsp_rdata(d_rsp_rdata), .d_rsp_err(d_rsp_err),
        .gpio_in(gpio_in), .gpio_out(gpio_out), .uart_rx(uart_rx), .uart_tx(uart_tx), .irq_timer(irq_timer), .irq_external(irq_external)
    );
endmodule
