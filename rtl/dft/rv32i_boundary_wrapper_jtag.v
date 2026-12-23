// Educational IEEE 1500-inspired boundary wrapper, direct WSC.
// permit is a reset-latched maintenance ownership condition, stable during scans.
// CPU clock/reset are NOT controlled by this module; no internal scan yet.
module rv32i_boundary_wrapper_jtag #(parameter NI=72, NO=105)(
 input wire wrck,wrstn,test_reset,select_wir,capture_wr,shift_wr,update_wr,wsi,permit,
 input wire [NI-1:0] ext_in,
 input wire [NO-1:0] core_out,
 output wire [NI-1:0] core_in,
 output wire [NO-1:0] ext_out,
 output wire wso,
 output wire [2:0] active_instruction
);
 localparam [2:0] EXTEST=0, INTEST=1, SAMPLE=2, BYPASS=7;
 reg [2:0] wir_shift,wir_active;
 reg [NI+NO-1:0] wbr_shift,wbr_update;
 reg wby;
 wire in_test=permit && wir_active==INTEST;
 wire ex_test=permit && wir_active==EXTEST;
 wire use_wbr=wir_active==INTEST || wir_active==EXTEST || wir_active==SAMPLE;
 assign active_instruction=wir_active;
 assign core_in=in_test ? wbr_update[NI-1:0] : ex_test ? {NI{1'b0}} : ext_in;
 assign ext_out=ex_test ? wbr_update[NI+NO-1:NI] : in_test ? {NO{1'b0}} : core_out;
 assign wso=select_wir ? wir_shift[0] : use_wbr ? wbr_shift[0] : wby;
 always @(posedge wrck or negedge wrstn) begin
  if(!wrstn) begin wir_shift<=0;wbr_shift<=0;wby<=0;end
  else if(test_reset) begin wir_shift<=0;wbr_shift<=0;wby<=0;end
  else if(select_wir) begin
   if(capture_wr) wir_shift<=3'b001;
   else if(shift_wr) wir_shift<={wsi,wir_shift[2:1]};
  end else if(use_wbr) begin
   if(capture_wr) wbr_shift<={ex_test ? ext_out : core_out, in_test ? core_in : ext_in};
   else if(shift_wr) wbr_shift<={wsi,wbr_shift[NI+NO-1:1]};
  end else begin
   if(capture_wr) wby<=0;
   else if(shift_wr) wby<=wsi;
  end
 end
 always @(negedge wrck or negedge wrstn) begin
  if(!wrstn) begin wir_active<=BYPASS;wbr_update<=0;end
  else if(test_reset) begin wir_active<=BYPASS;wbr_update<=0;end
  else if(update_wr) begin
   if(select_wir) wir_active<=wir_shift;
   else if(use_wbr) wbr_update<=wbr_shift;
  end
 end
endmodule
