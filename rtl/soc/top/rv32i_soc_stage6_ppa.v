`timescale 1ns/1ps
// Stage6 mapping wrapper only. Stage4 RTL and Stage5 firmware stay frozen.
module rv32i_soc_stage6_ppa (
    input wire clk, rst_n,
    input wire [31:0] gpio_in,
    output wire [31:0] gpio_out,
    input wire uart_rx,
    output wire uart_tx
);
    rv32i_soc_stage4 #(
        .ROM_HEX("firmware/stage5_o2_firmware.hex"),
        .ICACHE_ENABLE(1), .DCACHE_ENABLE(1),
        .TRACE_ENABLE(0), .UART_CLKS_PER_BIT(825)
    ) u_soc (
        .clk(clk), .rst_n(rst_n),
        .gpio_in(gpio_in), .gpio_out(gpio_out),
        .uart_rx(uart_rx), .uart_tx(uart_tx)
    );
endmodule
