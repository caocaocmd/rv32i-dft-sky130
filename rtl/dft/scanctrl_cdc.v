// Educational bundled-data toggle mailbox. Common reset; one command outstanding.
// Control: [0] submit rising edge; [3:1] opcode; [7:4] reserved zero.
// Status: [7] pending [6] done [5] command error [4] busy submission rejected.
// WIR must be held INTEST throughout an accepted transaction; no asynchronous
// mode change while a pulse is armed. TLR is not a cancellation protocol.
module scanctrl_cdc(input wire tck,clk,rst_n,
 input wire [7:0] control, input wire intest, test_active, maintenance_ready,test_ready,
 output wire [7:0] status,output reg reset_release,shift_mode,step);
 reg start_d,req_t,ack_seen,done_t,err_t,reject_t;
 reg [7:0] mailbox;
 reg ack_s,err_s;
 (* async_reg="true" *) reg ack_meta,ack_sync,req_meta,req_sync,ir_meta,ir_sync;
 wire pending=(req_t!=ack_seen);
 assign status={pending,done_t,err_t,reject_t,4'b0};
 always @(posedge tck or negedge rst_n) begin
   if(!rst_n) begin start_d<=0;req_t<=0;ack_seen<=0;done_t<=0;err_t<=0;reject_t<=0;mailbox<=0;ack_meta<=0;ack_sync<=0;end
   else begin
     ack_meta<=ack_s;ack_sync<=ack_meta;start_d<=control[0];
     if(ack_sync!=ack_seen)begin ack_seen<=ack_sync;done_t<=1;err_t<=err_s;end
     if(control[0]&&!start_d)begin
       if(pending)reject_t<=1;
       else begin mailbox<=control;req_t<=~req_t;done_t<=0;err_t<=0;reject_t<=0;end
     end
   end
 end
 localparam IDLE=0,WAIT_READY=1,WAIT_RESET=2,PULSE=3,SETTLE=4;
 reg [2:0] state;
 reg [3:0] timer;
 wire permit=ir_sync && test_active && maintenance_ready;
 always @(posedge clk or negedge rst_n) begin
   if(!rst_n)begin req_meta<=0;req_sync<=0;ir_meta<=0;ir_sync<=0;ack_s<=0;err_s<=0;reset_release<=0;shift_mode<=0;step<=0;state<=IDLE;timer<=0;end
   else begin
     req_meta<=req_t;req_sync<=req_meta;ir_meta<=intest;ir_sync<=ir_meta;
     step<=0;
     if(!permit)begin reset_release<=0;shift_mode<=0;end
     case(state)
       IDLE:if(req_sync!=ack_s)begin
         timer<=0;err_s<=0;
         if(mailbox[7:4]!=0 || mailbox[3:1]>4)begin err_s<=1;ack_s<=req_sync;end
         else if(mailbox[3:1]==0)begin reset_release<=0;shift_mode<=0;state<=WAIT_RESET;end
         else if(!permit)begin err_s<=1;ack_s<=req_sync;end
         else case(mailbox[3:1])
           1:begin reset_release<=1;shift_mode<=0;state<=WAIT_READY;end
           2,3:begin
             if(!test_ready)err_s<=1;
             else shift_mode<=(mailbox[3:1]==2);
             ack_s<=req_sync;
           end
           4:begin
             if(!test_ready)begin err_s<=1;ack_s<=req_sync;end
             else begin step<=1;state<=PULSE;end
           end
           default:begin err_s<=1;ack_s<=req_sync;end
         endcase
       end
       WAIT_READY:begin
         if(!permit || timer==15)begin reset_release<=0;shift_mode<=0;err_s<=1;ack_s<=req_sync;state<=IDLE;end
         else if(test_ready)begin ack_s<=req_sync;state<=IDLE;end
         else timer<=timer+1'b1;
       end
       WAIT_RESET:begin
         if(!test_ready)begin ack_s<=req_sync;state<=IDLE;end
         else if(timer==15)begin err_s<=1;ack_s<=req_sync;state<=IDLE;end
         else timer<=timer+1'b1;
       end
       PULSE:begin if(!permit || !test_ready)err_s<=1;state<=SETTLE;end
       SETTLE:begin if(!permit || !test_ready)err_s<=1;ack_s<=req_sync;state<=IDLE;end
       default:begin state<=IDLE;reset_release<=0;shift_mode<=0;err_s<=1;ack_s<=req_sync;end
     endcase
   end
 end
endmodule
