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
