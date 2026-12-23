`timescale 1ns/1ps
// SCANCTRL7C: TAP-controlled five-live-FF partition drives the 54,654-bit
// behavioral functional Capture CUT. Snapshot[5] is live maint_mode.
module scanctrl7c_live_capture_integration (
  input wire clk, input wire tck, input wire rst_n,
  input wire tms, input wire tdi,
  input wire test_strap, input wire maintenance_strap, input wire func_rst_n,
  input wire parallel_clock_enable,
  input wire [31:0] wpi,
  input wire [379:0] seq_snapshot,
  input wire [31:0] sram_dout,
  output wire tdo, output wire tdo_oe,
  output wire [3:0] tap_state, output wire [3:0] active_ir,
  output wire [2:0] sib_open, output wire [2:0] wrapper_ir,
  output wire [23:0] instrument_control, output wire [7:0] scan_status,
  output wire [31:0] wpo, output wire parallel_active,
  output wire cpu_clk, output wire cpu_rst_n,
  output wire test_active, output wire test_ready,
  output wire maintenance_ready,
  output wire reset_release, output wire shift_mode, output wire step,
  output wire capture_cpu_clk, output wire capture_cpu_reset_n,
  output wire maint_mode, output wire maint_mode_d,
  output wire release_q, output wire mode_sampled,
  output wire strap_q, output wire gate_open,
  output wire ref_match,
  output wire [379:0] live_snapshot_observe,
  output wire [54653:0] scan_q_observe,
  output wire [54653:0] scan_d_observe,
  output wire [54653:0] scan_de_observe,
  output wire [54653:0] scan_de_mask_observe,
  output wire [54653:0] capture_next_observe,
  output wire [3415:0] sce_leaf_observe
);
  wire [31:0] capture_scan_in;
  wire [31:0] capture_scan_out;

  scanctrl3_serial_demo_parallel_live5 u_serial (
    .clk(clk), .tck(tck), .rst_n(rst_n), .tms(tms), .tdi(tdi),
    .test_strap(test_strap), .maintenance_strap(maintenance_strap),
    .func_rst_n(func_rst_n), .parallel_clock_enable(parallel_clock_enable),
    .parallel_active(parallel_active), .seq_snapshot(seq_snapshot),
    .tdo(tdo), .tdo_oe(tdo_oe), .tap_state(tap_state),
    .active_ir(active_ir), .sib_open(sib_open), .wrapper_ir(wrapper_ir),
    .instrument_control(instrument_control), .scan_status(scan_status),
    .cpu_clk(cpu_clk), .cpu_rst_n(cpu_rst_n),
    .test_active(test_active), .test_ready(test_ready),
    .maintenance_ready(maintenance_ready),
    .reset_release(reset_release), .shift_mode(shift_mode), .step(step),
    .maint_mode(maint_mode), .maint_mode_d(maint_mode_d),
    .release_q(release_q), .mode_sampled(mode_sampled),
    .strap_q(strap_q), .gate_open(gate_open), .ref_match(ref_match)
  );

  scanctrl5a_access_adapter_cut u_access (
    .wpi(wpi), .capture_scan_out(capture_scan_out),
    .parallel_shift(shift_mode), .cpu_test_ready(test_ready),
    .wrapper_ir(wrapper_ir), .capture_scan_in(capture_scan_in),
    .wpo(wpo), .parallel_active(parallel_active),
    .sce_leaf_observe(sce_leaf_observe)
  );

  scanctrl7c_snapshot_overlay u_overlay (
    .frozen_snapshot(seq_snapshot),
    .live_maint_mode(maint_mode),
    .live_release_q(release_q), .live_mode_sampled(mode_sampled),
    .live_strap_q(strap_q), .live_gate_open(gate_open),
    .live_snapshot(live_snapshot_observe)
  );

  scanctrl4_functional_capture_cut u_capture (
    .clk(clk), .rst_n(cpu_rst_n),
    .seq_snapshot(live_snapshot_observe), .sram_dout(sram_dout),
    .scan_in(capture_scan_in), .scan_enable_cut(parallel_active),
    .scan_out(capture_scan_out), .cpu_clk(capture_cpu_clk),
    .cpu_reset_n(capture_cpu_reset_n),
    .scan_q_observe(scan_q_observe), .scan_d_observe(scan_d_observe),
    .scan_de_observe(scan_de_observe),
    .scan_de_mask_observe(scan_de_mask_observe),
    .capture_next_observe(capture_next_observe)
  );
endmodule
