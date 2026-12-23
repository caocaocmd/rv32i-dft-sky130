// Boot-only logical word allocator. No physical row/column repair.
// Source table must remain stable while busy. Start only with a completed test.
module bira #(parameter DEPTH=1024, AW=(DEPTH<=1?1:$clog2(DEPTH))) (
 input wire clk,rst_n,start,test_complete,test_fail,test_cfg_error,
 input wire [2:0] fault_count,input wire fault_overflow,
 output wire [1:0] table_index,input wire table_valid,
 input wire [AW-1:0] table_addr,input wire table_mask_nonzero,
 output reg busy,done,map_valid,unrepairable,
 output reg [2:0] reason,map_count,
 output wire [3:0] map_enable,output wire [4*AW-1:0] map_addresses
);
 // reason: 0 success, 1 incomplete/config error, 2 capacity,
 // 3 inconsistent fail/count, 4 invalid entry, 5 duplicate, 6 source changed.
 reg [2:0] total,idx;
 reg [AW-1:0] staged[0:3];
 reg duplicate; integer i;
 assign table_index=idx[1:0];
 always @* begin
  duplicate=0;
  for(i=0;i<4;i=i+1) if(i<idx && staged[i]==table_addr) duplicate=1;
 end
 genvar k;
 generate for(k=0;k<4;k=k+1) begin:g_map
  assign map_enable[k]=map_valid && k<map_count;
  assign map_addresses[k*AW+:AW]=map_enable[k]?staged[k]:{AW{1'b0}};
 end endgenerate
 // Entries need not reset: validity masks all uncommitted data.
 always @(posedge clk) if(rst_n && busy && fault_count==total && !fault_overflow && !test_cfg_error && test_fail && table_valid && table_mask_nonzero && table_addr<DEPTH && !duplicate)
  staged[idx[1:0]]<=table_addr;
 task reject;
 input [2:0] why;
 begin busy<=0;done<=1;map_valid<=0;unrepairable<=1;reason<=why;map_count<=0;end
 endtask
 always @(posedge clk or negedge rst_n) begin
  if(!rst_n)begin busy<=0;done<=0;map_valid<=0;unrepairable<=0;reason<=0;map_count<=0;total<=0;idx<=0;end
  else begin
   done<=0;
   if(!busy && start)begin
    map_valid<=0;map_count<=0;unrepairable<=0;reason<=0;idx<=0;total<=fault_count;
    if(!test_complete || test_cfg_error)reject(1);
    else if(fault_overflow || fault_count>4)reject(2);
    else if(test_fail != (fault_count!=0))reject(3);
    else if(fault_count==0)begin done<=1;map_valid<=1;end
    else busy<=1;
   end else if(busy)begin
    if(fault_count!=total || fault_overflow || test_cfg_error || !test_fail)reject(6);
    else if(!table_valid || !table_mask_nonzero || table_addr>=DEPTH)reject(4);
    else if(duplicate)reject(5);
    else if(idx+3'd1==total)begin busy<=0;done<=1;map_valid<=1;map_count<=total;end
    else idx<=idx+1'b1;
   end
  end
 end
endmodule
