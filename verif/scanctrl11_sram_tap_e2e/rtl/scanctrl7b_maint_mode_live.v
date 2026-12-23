`timescale 1ns/1ps
// Snapshot index 5, extracted from frozen PARALLEL1 mapped connectivity.
// MUX instance: $abc$384164$blif$384164$1877
// DFF instance: $auto$ff.cc:337:slice$52660
// A0=maintenance_strap[78], A1=Q(maint_mode)[41228],
// S=mode_sampled[65172], X=D[65173], CLK=clk[2], RESET_B=rst_n[3].
module scanctrl7b_maint_mode_live (
  input  wire clk,
  input  wire rst_n,
  input  wire mode_sampled,
  input  wire maintenance_strap,
  output wire maint_mode_q,
  output wire maint_mode_d
);
  sky130_fd_sc_hd__mux2_2 u_mapped_mux_1877 (
    .A0(maintenance_strap), .A1(maint_mode_q),
    .S(mode_sampled), .X(maint_mode_d)
  );
  sky130_fd_sc_hd__dfrtp_1 u_mapped_ff_52660 (
    .CLK(clk), .D(maint_mode_d), .RESET_B(rst_n), .Q(maint_mode_q)
  );
endmodule
