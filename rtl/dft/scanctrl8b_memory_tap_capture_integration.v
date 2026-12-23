`timescale 1ns/1ps
// SCANCTRL8B: 334-FF Memory cut drives state8/state1 into the frozen SCANCTRL7C
// TAP/Capture integration. Capture-ready override is explicit and test-only.
`timescale 1ns/1ps
// SCANCTRL7C: TAP-controlled five-live-FF partition drives the 54,654-bit
// behavioral functional Capture CUT. Snapshot[5] is live maint_mode.
module scanctrl8b_memory_tap_capture_integration (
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
  output wire [3415:0] sce_leaf_observe,
  input wire mem_rst_n,
  input wire synthetic_ready_override,
  output wire memory_state8_q, output wire memory_state1_q,
  output wire [333:0] memory_q_observe,
  output wire [333:0] memory_d_observe,
  output wire [333:0] memory_de_observe,
  output wire [379:0] effective_snapshot_observe
);
  wire [32:0] memory_snapshot_cut;
  assign memory_snapshot_cut[0] = seq_snapshot[36];
  assign memory_snapshot_cut[1] = seq_snapshot[37];
  assign memory_snapshot_cut[2] = seq_snapshot[317];
  assign memory_snapshot_cut[3] = seq_snapshot[319];
  assign memory_snapshot_cut[4] = seq_snapshot[321];
  assign memory_snapshot_cut[5] = seq_snapshot[323];
  assign memory_snapshot_cut[6] = seq_snapshot[325];
  assign memory_snapshot_cut[7] = seq_snapshot[327];
  assign memory_snapshot_cut[8] = seq_snapshot[329];
  assign memory_snapshot_cut[9] = seq_snapshot[331];
  assign memory_snapshot_cut[10] = seq_snapshot[333];
  assign memory_snapshot_cut[11] = seq_snapshot[335];
  assign memory_snapshot_cut[12] = seq_snapshot[337];
  assign memory_snapshot_cut[13] = seq_snapshot[339];
  assign memory_snapshot_cut[14] = seq_snapshot[341];
  assign memory_snapshot_cut[15] = seq_snapshot[343];
  assign memory_snapshot_cut[16] = seq_snapshot[345];
  assign memory_snapshot_cut[17] = seq_snapshot[347];
  assign memory_snapshot_cut[18] = seq_snapshot[349];
  assign memory_snapshot_cut[19] = seq_snapshot[351];
  assign memory_snapshot_cut[20] = seq_snapshot[353];
  assign memory_snapshot_cut[21] = seq_snapshot[355];
  assign memory_snapshot_cut[22] = seq_snapshot[357];
  assign memory_snapshot_cut[23] = seq_snapshot[359];
  assign memory_snapshot_cut[24] = seq_snapshot[361];
  assign memory_snapshot_cut[25] = seq_snapshot[363];
  assign memory_snapshot_cut[26] = seq_snapshot[365];
  assign memory_snapshot_cut[27] = seq_snapshot[367];
  assign memory_snapshot_cut[28] = seq_snapshot[369];
  assign memory_snapshot_cut[29] = seq_snapshot[371];
  assign memory_snapshot_cut[30] = seq_snapshot[373];
  assign memory_snapshot_cut[31] = seq_snapshot[375];
  assign memory_snapshot_cut[32] = seq_snapshot[377];
  reg [379:0] effective_snapshot;

  scanctrl8a_memory_core_closed_cut #(.SEED(1)) u_memory_partition (
    .clk(clk), .rst_n(mem_rst_n),
    .snapshot_cut(memory_snapshot_cut),
    .sram_dout_cut(sram_dout),
    .q_observe(memory_q_observe),
    .d_observe(memory_d_observe),
    .de_observe(memory_de_observe),
    .state8_q(memory_state8_q),
    .state1_q(memory_state1_q)
  );

  always @* begin
    effective_snapshot = seq_snapshot;
    if (synthetic_ready_override) begin
      effective_snapshot[4] = 1'b1;
      effective_snapshot[6] = 1'b0;
    end else begin
      effective_snapshot[4] = memory_state8_q;
      effective_snapshot[6] = memory_state1_q;
    end
  end
  assign effective_snapshot_observe = effective_snapshot;


  wire [31:0] capture_scan_in;
  wire [31:0] capture_scan_out;

  scanctrl3_serial_demo_parallel_live5 u_serial (
    .clk(clk), .tck(tck), .rst_n(rst_n), .tms(tms), .tdi(tdi),
    .test_strap(test_strap), .maintenance_strap(maintenance_strap),
    .func_rst_n(func_rst_n), .parallel_clock_enable(parallel_clock_enable),
    .parallel_active(parallel_active), .seq_snapshot(effective_snapshot),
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
    .frozen_snapshot(effective_snapshot),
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
