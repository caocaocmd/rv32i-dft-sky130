// Educational single-source clock control. External test inputs are synchronous
// to clk; strap stable around reset and first rising edge. Clock must run in reset.
module cpu_test_control_state_ref(input wire clk,rst_n,func_rst_n,maint_mode,maintenance_ready,
 input wire test_strap,test_reset_release,test_step,
 output wire cpu_clk,cpu_rst_n,test_active,test_ready,
 output wire sampled_o,strap_q_o,release_q_o,gate_open_o);
 reg sampled,strap_q,release_q;
 reg gate_open;
 always @(posedge clk or negedge rst_n) begin
   if(!rst_n) begin sampled<=0;strap_q<=0;end
   else if(!sampled) begin sampled<=1;strap_q<=test_strap;end
 end
 assign test_active=sampled && strap_q && maint_mode;
 // A reset release is accepted only after the CPU clock has stopped.
 always @(posedge clk or negedge rst_n) begin
   if(!rst_n) release_q<=0;
   else if(!test_active || !maintenance_ready || !test_reset_release) release_q<=0;
   else if(!gate_open) release_q<=1;
 end
 // No asynchronous set/reset on the gate enable: never truncate a high pulse.
 // During reset and before successful maintenance boot, forward clk as before.
 always @(negedge clk) begin
   if(!rst_n || !test_active || !maintenance_ready) gate_open<=1;
   else gate_open<=release_q && test_reset_release && test_step;
 end
 assign cpu_clk=clk & gate_open;
 assign cpu_rst_n=rst_n && (test_active ? release_q : func_rst_n);
 assign test_ready=rst_n && test_active && maintenance_ready && release_q;
 assign sampled_o=sampled;
 assign strap_q_o=strap_q;
 assign release_q_o=release_q;
 assign gate_open_o=gate_open;
endmodule
