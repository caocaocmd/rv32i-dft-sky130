// Input observation or output override boundary cell, no physical pad.
module jtag_boundary_cell #(parameter OUTPUT_CELL=0)(
 input wire tck,trst_n,capture,shift,update,extest,
 input wire serial_in, functional_in, observed_pin,
 output reg serial_out, output wire functional_out
);
 reg update_latch;
 always @(posedge tck or negedge trst_n) begin
   if(!trst_n) serial_out<=0;
   else if(capture) serial_out<=observed_pin;
   else if(shift) serial_out<=serial_in;
 end
 always @(negedge tck or negedge trst_n) begin
   if(!trst_n) update_latch<=0;
   else if(update) update_latch<=serial_out;
 end
 assign functional_out=(OUTPUT_CELL && extest)?update_latch:functional_in;
endmodule
