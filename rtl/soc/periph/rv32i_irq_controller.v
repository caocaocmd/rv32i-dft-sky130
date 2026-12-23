`timescale 1ns/1ps
// Simple local level-sensitive UART IRQ concentrator. All inputs synchronous.
// No claim/complete register: service the peripheral or mask its source.
module rv32i_irq_controller (
    input wire clk,rst_n,
    input wire [2:0] sources,
    input wire enable_write,
    input wire [2:0] enable_data,
    output reg [2:0] enable_mask,
    output wire [2:0] active,
    output wire irq_external
);
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) enable_mask<=3'b000;
        else if(enable_write) enable_mask<=enable_data;
    end
    assign active=sources & enable_mask;
    assign irq_external=rst_n && (|active);
endmodule
