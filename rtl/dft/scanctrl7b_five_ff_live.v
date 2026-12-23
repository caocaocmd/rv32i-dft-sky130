`timescale 1ns/1ps
// Five-live-FF partition: the new SoC-level maint_mode state feeds the existing
// four-FF CPU test-control mapped cut. Snapshot indices 4 and 6 remain frozen.
module scanctrl7b_five_ff_live (
  input wire clk, input wire rst_n, input wire func_rst_n,
  input wire cpu_test_reset_release, input wire cpu_test_step,
  input wire cpu_test_strap, input wire maintenance_strap,
  input wire frozen_state8, input wire frozen_state1,
  output wire maint_mode_q, output wire maint_mode_d,
  output wire release_q, output wire mode_sampled,
  output wire strap_q, output wire gate_open,
  output wire cpu_clk_gated, output wire cpu_rst_n,
  output wire test_active, output wire test_ready,
  output wire maintenance_ready,
  output wire release_d, output wire mode_sampled_d,
  output wire strap_d, output wire gate_open_d
);
  scanctrl7b_maint_mode_live u_maint_mode_live (
    .clk(clk), .rst_n(rst_n), .mode_sampled(mode_sampled),
    .maintenance_strap(maintenance_strap),
    .maint_mode_q(maint_mode_q), .maint_mode_d(maint_mode_d)
  );

  scanctrl6b_four_ff_live u_live4 (
    .clk(clk), .rst_n(rst_n),
    .cpu_test_reset_release(cpu_test_reset_release),
    .cpu_test_step(cpu_test_step), .cpu_test_strap(cpu_test_strap),
    .frozen_state8(frozen_state8), .frozen_maint_mode(maint_mode_q),
    .frozen_state1(frozen_state1),
    .release_q(release_q), .mode_sampled(mode_sampled),
    .strap_q(strap_q), .gate_open(gate_open),
    .cpu_clk_gated(cpu_clk_gated), .test_active(test_active),
    .maintenance_ready(maintenance_ready),
    .release_d(release_d), .mode_sampled_d(mode_sampled_d),
    .strap_d(strap_d), .gate_open_d(gate_open_d)
  );

  assign cpu_rst_n = rst_n && (test_active ? release_q : func_rst_n);
  assign test_ready = rst_n && test_active && maintenance_ready && release_q;
endmodule
