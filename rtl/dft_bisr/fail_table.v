// Bounded unique logical word failure table. Does not repair or diagnose physical rows.
module fail_table #(parameter AW=10,DW=32,SLOTS=4,CW=$clog2(SLOTS+1),IW=(SLOTS<=1?1:$clog2(SLOTS))) (
 input wire clk,rst_n,clear,event_valid,
 input wire [AW-1:0] event_addr,input wire [DW-1:0] event_mask,
 output reg [CW-1:0] count,output reg overflow,
 input wire [IW-1:0] read_index,output reg read_valid,
 output reg [AW-1:0] read_addr,output reg [DW-1:0] read_mask);
 reg [AW-1:0] addresses[0:SLOTS-1];
 reg [DW-1:0] masks[0:SLOTS-1];
 reg hit;reg [IW-1:0] hit_index;integer i;
 always @* begin
  hit=0;hit_index=0;
  for(i=0;i<SLOTS;i=i+1) if(i<count && addresses[i]==event_addr)begin hit=1;hit_index=i;end
  read_valid=0;read_addr=0;read_mask=0;
  if(read_index<SLOTS && read_index<count)begin read_valid=1;read_addr=addresses[read_index];read_mask=masks[read_index];end
 end
 // Invalid entries need not be reset; count guards all reads and comparisons.
 always @(posedge clk) if(rst_n && !clear && event_valid && (|event_mask)) begin
  if(hit) masks[hit_index]<=masks[hit_index]|event_mask;
  else if(count<SLOTS)begin addresses[count]<=event_addr;masks[count]<=event_mask;end
 end
 always @(posedge clk or negedge rst_n) begin
  if(!rst_n)begin count<=0;overflow<=0;end
  else if(clear)begin count<=0;overflow<=0;end
  else if(event_valid && (|event_mask) && !hit)begin
   if(count<SLOTS)count<=count+1'b1;else overflow<=1;
  end
 end
endmodule
