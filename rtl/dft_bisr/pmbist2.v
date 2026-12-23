module pmbist2 #(parameter DEPTH=1024,DW=32,AW=(DEPTH<=1?1:$clog2(DEPTH)),SLOTS=4,CW=$clog2(SLOTS+1),IW=(SLOTS<=1?1:$clog2(SLOTS))) (
 input wire clk,rst_n,start,cfg_we,input wire [2:0] cfg_addr,input wire [7:0] cfg_data,input wire [3:0] cfg_len,
 output wire cfg_ready,cfg_error,req,we,output wire [AW-1:0] addr,output wire [DW-1:0] wdata,input wire [DW-1:0] rdata,
 output wire busy,done,fail,output wire [AW-1:0] first_addr,output wire [2:0] first_phase,output wire [DW-1:0] first_expected,first_actual,
 output wire mismatch_valid,output wire [AW-1:0] mismatch_addr,output wire [DW-1:0] mismatch_mask,
 output wire [CW-1:0] count,output wire overflow,input wire [IW-1:0] read_index,
 output wire read_valid,output wire [AW-1:0] read_addr,output wire [DW-1:0] read_mask);
 pmbist_collect #(.DEPTH(DEPTH),.DW(DW),.AW(AW)) u_test(.*);
 fail_table #(.AW(AW),.DW(DW),.SLOTS(SLOTS),.CW(CW),.IW(IW)) u_table(
  .clk(clk),.rst_n(rst_n),.clear(start&&!busy),.event_valid(mismatch_valid),.event_addr(mismatch_addr),.event_mask(mismatch_mask),
  .count(count),.overflow(overflow),.read_index(read_index),.read_valid(read_valid),.read_addr(read_addr),.read_mask(read_mask));
endmodule
