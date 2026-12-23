`timescale 1ns/1ps
// Single-clock RV32 machine timer. This is a local MMIO map, not a CLINT.
module rv32i_machine_timer (
    input wire clk,rst_n,
    input wire write_time_lo,write_time_hi,write_cmp_lo,write_cmp_hi,
    input wire [31:0] wdata,input wire [3:0] wstrb,
    output reg [63:0] mtime,mtimecmp,
    output wire irq_timer
);
    function [31:0] merge_bytes;
        input [31:0] old_word,new_word;
        input [3:0] mask;
        integer j;
        begin
            for(j=0;j<4;j=j+1)
                merge_bytes[8*j+:8] = mask[j] ? new_word[8*j+:8] : old_word[8*j+:8];
        end
    endfunction
    // Level-sensitive; no separate acknowledge or sticky pending latch.
    assign irq_timer = rst_n && (mtime >= mtimecmp);
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            mtime <= 64'd0;
            mtimecmp <= 64'hffffffffffffffff;
        end else begin
            // A nonempty time write replaces one half and suppresses this tick.
            if(write_time_lo && (|wstrb))
                mtime <= {mtime[63:32],merge_bytes(mtime[31:0],wdata,wstrb)};
            else if(write_time_hi && (|wstrb))
                mtime <= {merge_bytes(mtime[63:32],wdata,wstrb),mtime[31:0]};
            else
                mtime <= mtime + 64'd1;
            if(write_cmp_lo && (|wstrb))
                mtimecmp[31:0] <= merge_bytes(mtimecmp[31:0],wdata,wstrb);
            if(write_cmp_hi && (|wstrb))
                mtimecmp[63:32] <= merge_bytes(mtimecmp[63:32],wdata,wstrb);
        end
    end
endmodule
