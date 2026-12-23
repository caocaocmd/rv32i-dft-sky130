`timescale 1ns/1ps
// Five live non-scan states overlay the frozen 380-bit sequential snapshot.
module scanctrl7c_snapshot_overlay (
  input wire [379:0] frozen_snapshot,
  input wire live_maint_mode,
  input wire live_release_q,
  input wire live_mode_sampled,
  input wire live_strap_q,
  input wire live_gate_open,
  output reg [379:0] live_snapshot
);
  always @* begin
    live_snapshot = frozen_snapshot;
    live_snapshot[5]   = live_maint_mode;
    live_snapshot[30]  = live_release_q;
    live_snapshot[132] = live_mode_sampled;
    live_snapshot[221] = live_strap_q;
    live_snapshot[379] = live_gate_open;
  end
endmodule
