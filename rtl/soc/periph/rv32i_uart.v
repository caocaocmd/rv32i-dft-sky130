`timescale 1ns/1ps
// 8N1, integer clocks/bit >= 4, one TX shift register and one RX byte.
// Receiver uses a two-FF synchronizer; old unread byte is preserved on overrun.
module rv32i_uart #(
    parameter integer CLKS_PER_BIT=825
)(
    input wire clk, rst_n,
    input wire rx, output wire tx,
    input wire tx_push, input wire [7:0] tx_data, output wire tx_ready,
    input wire rx_pop, output reg [7:0] rx_data, output reg rx_valid,
    input wire clear_overrun, clear_framing,
    output reg overrun, framing
);
    localparam integer CW=$clog2(CLKS_PER_BIT);
    localparam [CW-1:0] BIT_LAST=CW'(CLKS_PER_BIT-1);
    localparam [CW-1:0] HALF_LAST=CW'(CLKS_PER_BIT/2-1);
    // Synchronized RX. Reset deassertion assumes a shared synchronized reset.
    reg rx_meta,rx_sync;
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin rx_meta<=1;rx_sync<=1;end
        else begin rx_meta<=rx;rx_sync<=rx_meta;end
    end
    reg [9:0] tx_shift;
    reg [3:0] tx_left;
    reg [CW-1:0] tx_count;
    assign tx_ready=(tx_left==0);
    assign tx=tx_shift[0];
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin tx_shift<=10'h3ff;tx_left<=0;tx_count<=0;end
        else if(tx_ready) begin
            if(tx_push) begin tx_shift<={1'b1,tx_data,1'b0};tx_left<=10;tx_count<=BIT_LAST;end
        end else if(tx_count==0) begin
            tx_shift<={1'b1,tx_shift[9:1]};tx_left<=tx_left-1'b1;tx_count<=BIT_LAST;
        end else tx_count<=tx_count-1'b1;
    end

    localparam [1:0] IDLE=0, START=1, DATA=2, STOP=3;
    reg [1:0] rx_state;
    reg [CW-1:0] rx_count;
    reg [2:0] rx_index;
    reg [7:0] rx_shift;
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            rx_state<=IDLE;rx_count<=0;rx_index<=0;rx_shift<=0;
            rx_data<=0;rx_valid<=0;overrun<=0;framing<=0;
        end else begin
            if(rx_pop) rx_valid<=0;
            if(clear_overrun) overrun<=0;
            if(clear_framing) framing<=0;
            case(rx_state)
                IDLE: if(!rx_sync) begin rx_state<=START;rx_count<=HALF_LAST;end
                START: if(rx_count==0) begin
                    if(!rx_sync) begin rx_state<=DATA;rx_count<=BIT_LAST;rx_index<=0;end
                    else rx_state<=IDLE;
                end else rx_count<=rx_count-1'b1;
                DATA: if(rx_count==0) begin
                    rx_shift[rx_index]<=rx_sync;
                    rx_count<=BIT_LAST;
                    if(rx_index==7) rx_state<=STOP;
                    else rx_index<=rx_index+1'b1;
                end else rx_count<=rx_count-1'b1;
                STOP: if(rx_count==0) begin
                    rx_state<=IDLE;
                    if(!rx_sync) framing<=1;
                    else if(rx_valid && !rx_pop) overrun<=1;
                    else begin rx_data<=rx_shift;rx_valid<=1;end
                end else rx_count<=rx_count-1'b1;
                default: rx_state<=IDLE;
            endcase
        end
    end
endmodule
