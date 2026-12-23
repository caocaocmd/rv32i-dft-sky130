// Eight programmable March elements, two operations per address maximum.
// Synchronous 1-cycle memory read. No stalls. Destructive test.
// Instruction: [0] descending, [1] two ops, [2] op0 write,
// [4:3] op0 background, [5] op1 write, [7:6] op1 background.
// Backgrounds: 0=0,1=1,2=...1010,3=...0101 (bit 0 is 0 for bg2).
module pmbist_collect #(
 parameter integer DEPTH=1024, DW=32, AW=(DEPTH<=1?1:$clog2(DEPTH))
)(input wire clk,rst_n,start,cfg_we,
 input wire [2:0] cfg_addr, input wire [7:0] cfg_data,
 input wire [3:0] cfg_len,
 output wire cfg_ready, output reg cfg_error,
 output wire req,we, output reg [AW-1:0] addr,
 output wire [DW-1:0] wdata, input wire [DW-1:0] rdata,
 output wire busy, output reg done,fail,
 output reg [AW-1:0] first_addr, output reg [2:0] first_phase,
 output reg [DW-1:0] first_expected,first_actual,
 output wire mismatch_valid, output wire [AW-1:0] mismatch_addr,
 output wire [DW-1:0] mismatch_mask);
 localparam [1:0] IDLE=0,ISSUE=1,SAMPLE=2,CHECK=3;
 localparam [AW-1:0] LAST=DEPTH-1;
 reg [7:0] prog[0:7];
 reg [7:0] valid;
 reg [3:0] length;
 reg [2:0] phase;
 reg second;
 reg [1:0] state;
 reg [DW-1:0] sample;
 wire [7:0] instr=prog[phase];
 wire desc=instr[0];
 wire opwrite=second?instr[5]:instr[2];
 wire [1:0] bg=second?instr[7:6]:instr[4:3];
 wire [2:0] next_phase=phase+3'd1;
 wire [7:0] next_instr=prog[next_phase];
 wire [7:0] first_instr=prog[0];
 reg valid_program;
 integer i;
 always @* begin
   valid_program=(cfg_len>=1 && cfg_len<=8);
   for(i=0;i<8;i=i+1) if(i<cfg_len && !valid[i]) valid_program=0;
 end
 function [DW-1:0] pattern;
   input [1:0] b; integer k;
   begin for(k=0;k<DW;k=k+1) case(b)
    0:pattern[k]=0; 1:pattern[k]=1; 2:pattern[k]=(k%2)!=0; 3:pattern[k]=(k%2)==0;
   endcase end
 endfunction
 assign busy=state!=IDLE;
 assign cfg_ready=rst_n && !busy && !start;
 assign req=rst_n && state==ISSUE;
 assign we=req && opwrite;
 assign wdata=pattern(bg);
 // Sampled by collector on the CHECK edge, including the final operation.
 assign mismatch_valid=rst_n && state==CHECK && (sample!=wdata);
 assign mismatch_addr=addr;
 assign mismatch_mask=sample^wdata;
 always @(posedge clk) if(cfg_ready && cfg_we) prog[cfg_addr]<=cfg_data;
 task advance_op;
 begin
   if(!second && instr[1]) begin second<=1; state<=ISSUE; end
   else begin
     second<=0;
     if((desc && addr==0)||(!desc && addr==LAST)) begin
       if({1'b0,phase}+4'd1==length) begin state<=IDLE;done<=1;end
       else begin phase<=next_phase;addr<=next_instr[0]?LAST:0;state<=ISSUE;end
     end else begin addr<=desc?addr-1'b1:addr+1'b1;state<=ISSUE;end
   end
 end
 endtask
 always @(posedge clk or negedge rst_n) begin
   if(!rst_n) begin valid<=0;length<=0;phase<=0;second<=0;state<=IDLE;addr<=0;sample<=0;
     done<=0;fail<=0;cfg_error<=0;first_addr<=0;first_phase<=0;first_expected<=0;first_actual<=0;
   end else begin
     done<=0;
     if(cfg_ready && cfg_we) valid[cfg_addr]<=1;
     case(state)
      IDLE:if(start) begin
        fail<=0;first_addr<=0;first_phase<=0;first_expected<=0;first_actual<=0;
        cfg_error<=!valid_program || cfg_we;
        if(!valid_program || cfg_we) done<=1;
        else begin length<=cfg_len;phase<=0;second<=0;addr<=first_instr[0]?LAST:0;state<=ISSUE;end
      end
      ISSUE:if(opwrite) advance_op();else state<=SAMPLE;
      SAMPLE:begin sample<=rdata;state<=CHECK;end
      CHECK:begin
        if(sample!=wdata && !fail) begin fail<=1;first_addr<=addr;first_phase<=phase;first_expected<=wdata;first_actual<=sample;end
        advance_op();
      end
      default:state<=IDLE;
     endcase
   end
 end
endmodule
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
// Destructive reset-time repair. Only one allocation attempt, then full logical retest.
// No CPU access before a successful retest. No runtime repair or nonvolatile state.
module bisr2_core (
 input wire clk,rst_n,
 input wire func_req,func_we,input wire [9:0] func_addr,input wire [31:0] func_wdata,input wire [3:0] func_wmask,
 output wire func_ready,func_rvalid,output wire [31:0] func_rdata,
 output wire boot_ready,boot_done,boot_fail,boot_busy,output reg [2:0] failure_reason,
 output reg raw_complete,raw_fail,raw_overflow,output reg [2:0] raw_count,
 output reg [9:0] raw_first_addr,output reg [2:0] raw_first_phase,
 output reg [31:0] raw_first_expected,raw_first_actual,
 output reg retest_complete,retest_fail,output wire [9:0] retest_first_addr,
 output wire [2:0] retest_first_phase,output wire [31:0] retest_first_expected,retest_first_actual,
 output wire map_valid,output wire [3:0] map_enable,output wire [39:0] map_addresses,output wire [2:0] map_count,bira_reason,
 output wire main_ce,main_we,output wire [9:0] main_addr,output wire [31:0] main_din,output wire [3:0] main_wmask,input wire [31:0] main_dout
);
 localparam [3:0] CFG=0,RAW_START=1,RAW_WAIT=2,ALLOC_START=3,ALLOC_WAIT=4,RETEST_START=5,RETEST_WAIT=6,RUN=7,LOCK=8;
 reg [3:0] state;
 reg [2:0] cfg_addr;
 reg [7:0] cfg_data;
 always @* case(cfg_addr)
  0:cfg_data=8'h04; // up(w0)
  1:cfg_data=8'h62; // up(r0,w1)
  2:cfg_data=8'h2a; // up(r1,w0)
  3:cfg_data=8'h63; // down(r0,w1)
  4:cfg_data=8'h2b; // down(r1,w0)
  5:cfg_data=8'h00; // up(r0)
  default:cfg_data=0;
 endcase
 wire cfg_ready,cfg_error,p_req,p_we,p_busy,p_done,p_fail;
 wire [9:0] p_addr,p_first_addr,table_addr;
 wire [2:0] p_first_phase,table_count;
 wire [31:0] p_wdata,p_first_expected,p_first_actual,table_mask;
 wire table_overflow,table_valid;
 wire [1:0] table_index;
 wire route_ready,route_rvalid;wire [31:0] route_rdata;
 wire testing=(state==RAW_WAIT || state==RETEST_WAIT);
 wire repair_enable=(state==RETEST_START || state==RETEST_WAIT || state==RUN);
 wire p_start=(state==RAW_START || state==RETEST_START);
 wire b_busy,b_done,b_unrepairable;
 pmbist2 u_test(.clk(clk),.rst_n(rst_n),.start(p_start),.cfg_we(state==CFG),.cfg_addr(cfg_addr),.cfg_data(cfg_data),.cfg_len(4'd6),
 .cfg_ready(cfg_ready),.cfg_error(cfg_error),.req(p_req),.we(p_we),.addr(p_addr),.wdata(p_wdata),.rdata(route_rdata),.busy(p_busy),.done(p_done),.fail(p_fail),
 .first_addr(p_first_addr),.first_phase(p_first_phase),.first_expected(p_first_expected),.first_actual(p_first_actual),
 .mismatch_valid(),.mismatch_addr(),.mismatch_mask(),.count(table_count),.overflow(table_overflow),.read_index(table_index),.read_valid(table_valid),.read_addr(table_addr),.read_mask(table_mask));
 // Allocation is finished before retest start clears the source fault table.
 // The committed map is stored in BIRA, independent of the collector.
 bira u_bira(.clk(clk),.rst_n(rst_n),.start(state==ALLOC_START),.test_complete(raw_complete),.test_fail(raw_fail),.test_cfg_error(cfg_error),
 .fault_count(table_count),.fault_overflow(table_overflow),.table_index(table_index),.table_valid(table_valid),.table_addr(table_addr),.table_mask_nonzero(|table_mask),
 .busy(b_busy),.done(b_done),.map_valid(map_valid),.unrepairable(b_unrepairable),.reason(bira_reason),.map_count(map_count),.map_enable(map_enable),.map_addresses(map_addresses));
 assign boot_ready=rst_n && state==RUN;
 assign boot_fail=rst_n && state==LOCK;
 assign boot_done=boot_ready || boot_fail;
 assign boot_busy=rst_n && !boot_done;
 assign func_ready=boot_ready && route_ready;
 assign func_rvalid=boot_ready && route_rvalid;
 assign func_rdata=boot_ready ? route_rdata : 32'b0;
 assign retest_first_addr=retest_complete?p_first_addr:10'b0;
 assign retest_first_phase=retest_complete?p_first_phase:3'b0;
 assign retest_first_expected=retest_complete?p_first_expected:32'b0;
 assign retest_first_actual=retest_complete?p_first_actual:32'b0;
 bisr_word_router u_route(.clk(clk),.rst_n(rst_n),.repair_enable(repair_enable),.map_valid(map_valid),.map_enable(map_enable),.map_addresses(map_addresses),
 .req(testing?p_req:(boot_ready&&func_req)),.we(testing?p_we:func_we),.addr(testing?p_addr:func_addr),.wdata(testing?p_wdata:func_wdata),.wmask(testing?4'hf:func_wmask),
 .ready(route_ready),.rvalid(route_rvalid),.rdata(route_rdata),.main_ce(main_ce),.main_we(main_we),.main_addr(main_addr),.main_din(main_din),.main_wmask(main_wmask),.main_dout(main_dout));
 always @(posedge clk or negedge rst_n) begin
  if(!rst_n) begin
   state<=CFG;cfg_addr<=0;failure_reason<=0;raw_complete<=0;raw_fail<=0;raw_overflow<=0;raw_count<=0;
   raw_first_addr<=0;raw_first_phase<=0;raw_first_expected<=0;raw_first_actual<=0;retest_complete<=0;retest_fail<=0;
  end else case(state)
   CFG:if(cfg_ready) begin if(cfg_addr==5)state<=RAW_START;else cfg_addr<=cfg_addr+1'b1;end
   RAW_START:state<=RAW_WAIT;
   RAW_WAIT:if(p_done)begin
    raw_complete<=1;raw_fail<=p_fail;raw_overflow<=table_overflow;raw_count<=table_count;
    raw_first_addr<=p_first_addr;raw_first_phase<=p_first_phase;raw_first_expected<=p_first_expected;raw_first_actual<=p_first_actual;
    if(cfg_error)begin failure_reason<=1;state<=LOCK;end else state<=ALLOC_START;
   end
   ALLOC_START:state<=ALLOC_WAIT;
   ALLOC_WAIT:if(b_done)begin
    if(!map_valid || b_unrepairable)begin failure_reason<=2;state<=LOCK;end else state<=RETEST_START;
   end
   RETEST_START:state<=RETEST_WAIT;
   RETEST_WAIT:if(p_done)begin
    retest_complete<=1;retest_fail<=p_fail||cfg_error||table_count!=0||table_overflow;
    if(p_fail||cfg_error||table_count!=0||table_overflow)begin failure_reason<=3;state<=LOCK;end else state<=RUN;
   end
   RUN:state<=RUN;
   LOCK:state<=LOCK;
   default:begin state<=LOCK;failure_reason<=4;end
  endcase
 end
endmodule
