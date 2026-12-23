// Word-level external redundancy. Map and mode must be stable while requests
// are in flight. Raw mode intentionally ignores map; mapped mode requires valid.
// One synchronous port, no response backpressure. rvalid is a one-cycle read flag.
module bisr_word_router (
 input wire clk,rst_n,repair_enable,map_valid,
 input wire [3:0] map_enable,input wire [39:0] map_addresses,
 input wire req,we,input wire [9:0] addr,input wire [31:0] wdata,input wire [3:0] wmask,
 output wire ready,output reg rvalid,output wire [31:0] rdata,
 output wire main_ce,main_we,output wire [9:0] main_addr,
 output wire [31:0] main_din,output wire [3:0] main_wmask,input wire [31:0] main_dout
);
 reg hit; reg [1:0] slot; integer i;
 always @* begin
  hit=0;slot=0;
  for(i=0;i<4;i=i+1) if(repair_enable && map_valid && map_enable[i] && addr==map_addresses[i*10+:10]) begin
   hit=1;slot=i;
  end
 end
 assign ready=rst_n && (!repair_enable || map_valid);
 wire fire=req && ready;
 assign main_ce=fire && !hit;
 assign main_we=we;
 assign main_addr=addr;
 assign main_din=wdata;
 assign main_wmask=wmask;
 reg [31:0] spare[0:3];
 reg read_spare;
 reg [31:0] spare_rdata;
 // Storage intentionally uninitialized like the macro. Reinitialize/test after mapping.
 integer b;
 always @(posedge clk) if(fire && hit) begin
  if(we) begin
   for(b=0;b<4;b=b+1) if(wmask[b]) spare[slot][b*8+:8]<=wdata[b*8+:8];
  end else spare_rdata<=spare[slot];
 end
 always @(posedge clk or negedge rst_n) begin
  if(!rst_n) begin rvalid<=0;read_spare<=0;end
  else begin
   rvalid<=fire&&!we;
   if(fire&&!we) read_spare<=hit;
  end
 end
 assign rdata=read_spare?spare_rdata:main_dout;
endmodule
