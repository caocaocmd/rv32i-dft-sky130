// One SIB, nearest TDO. Open selects the downstream instrument segment
// (physically before this SIB in the serial TDI -> TDO direction).
module ijtag_sib (
 input wire tck,trst_n,test_reset,select,capture,shift,update,
 input wire serial_in,segment_out,
 output wire serial_out,segment_in,segment_select,
 output reg is_open
);
 reg shift_bit;
 assign serial_out=shift_bit;
 assign segment_in=serial_in;
 assign segment_select=select && is_open;
 always @(posedge tck or negedge trst_n) begin
   if(!trst_n) shift_bit<=0;
   else if(test_reset) shift_bit<=0;
   else if(select && capture) shift_bit<=is_open;
   else if(select && shift) shift_bit<=is_open ? segment_out : serial_in;
 end
 always @(negedge tck or negedge trst_n) begin
   if(!trst_n) is_open<=0;
   else if(test_reset) is_open<=0;
   else if(select && update) is_open<=shift_bit;
 end
endmodule
