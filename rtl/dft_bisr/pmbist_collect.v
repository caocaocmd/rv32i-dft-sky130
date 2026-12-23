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
