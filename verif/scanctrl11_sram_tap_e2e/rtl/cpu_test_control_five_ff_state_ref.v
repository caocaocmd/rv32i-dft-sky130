`timescale 1ns/1ps
// Independent state reference for the fifth FF, using the mapped pin-level
// next-state equation. The original parent-SoC RTL source was not in the frozen
// evidence; this is a mapped-equation oracle, not parent-RTL equivalence.
module cpu_test_control_five_ff_state_ref (
  input wire clk, input wire rst_n, input wire func_rst_n,
  input wire cpu_test_reset_release, input wire cpu_test_step,
  input wire cpu_test_strap, input wire maintenance_strap,
  input wire frozen_state8, input wire frozen_state1,
  output wire maint_mode_q, output wire maint_mode_d,
  output wire release_q, output wire mode_sampled,
  output wire strap_q, output wire gate_open,
  output wire cpu_clk, output wire cpu_rst_n,
  output wire test_active, output wire test_ready,
  output wire maintenance_ready
);
  reg maint_mode_ref;
  wire sampled_ref, strap_ref, release_ref, gate_ref;

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) maint_mode_ref <= 1'b0;
    else if (!sampled_ref) maint_mode_ref <= maintenance_strap;
  end

  assign maint_mode_q = maint_mode_ref;
  assign maint_mode_d = sampled_ref ? maint_mode_ref : maintenance_strap;
  assign maintenance_ready = frozen_state8 & ~frozen_state1;

  cpu_test_control_state_ref u_ctrl_ref (
    .clk(clk), .rst_n(rst_n), .func_rst_n(func_rst_n),
    .maint_mode(maint_mode_ref), .maintenance_ready(maintenance_ready),
    .test_strap(cpu_test_strap),
    .test_reset_release(cpu_test_reset_release), .test_step(cpu_test_step),
    .cpu_clk(cpu_clk), .cpu_rst_n(cpu_rst_n),
    .test_active(test_active), .test_ready(test_ready),
    .sampled_o(sampled_ref), .strap_q_o(strap_ref),
    .release_q_o(release_ref), .gate_open_o(gate_ref)
  );

  assign mode_sampled = sampled_ref;
  assign strap_q = strap_ref;
  assign release_q = release_ref;
  assign gate_open = gate_ref;
endmodule
