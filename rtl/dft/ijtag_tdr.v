// Fixed 16-bit educational instrument access register, LSB first.
// status must be stable around Capture-DR. No CDC is implemented.
module ijtag_tdr (
 input wire tck,trst_n,test_reset,select,capture,shift,update,serial_in,
 input wire [7:0] status,
 output wire serial_out,
 output reg [7:0] control
);
 reg [15:0] shift_reg;
 assign serial_out=shift_reg[0];
 always @(posedge tck or negedge trst_n) begin
   if(!trst_n) shift_reg<=0;
   else if(test_reset) shift_reg<=0;
   else if(select && capture) shift_reg<={status,control};
   else if(select && shift) shift_reg<={serial_in,shift_reg[15:1]};
 end
 always @(negedge tck or negedge trst_n) begin
   if(!trst_n) control<=0;
   else if(test_reset) control<=0;
   else if(select && update) control<=shift_reg[7:0];
 end
endmodule
