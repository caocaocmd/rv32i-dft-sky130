`timescale 1ns/1ps
// Exact mapped D-cone/clock cut extracted from the frozen parallel1.json.
// Four mapped FFs are live; memory-controller snapshot Q bits 4/5/6 remain cutpoints.
module scanctrl6b_four_ff_live(
  input wire clk,
  input wire rst_n,
  input wire cpu_test_reset_release,
  input wire cpu_test_step,
  input wire cpu_test_strap,
  input wire frozen_state8,
  input wire frozen_maint_mode,
  input wire frozen_state1,
  output wire release_q,
  output wire mode_sampled,
  output wire strap_q,
  output wire gate_open,
  output wire cpu_clk_gated,
  output wire test_active,
  output wire maintenance_ready,
  output wire release_d,
  output wire mode_sampled_d,
  output wire strap_d,
  output wire gate_open_d
);
  wire n_2;
  wire n_3;
  wire n_70;
  wire n_71;
  wire n_72;
  wire n_37734;
  wire n_37735;
  wire n_39555;
  wire n_41228;
  wire n_41229;
  wire n_42867;
  wire n_42868;
  wire n_54077;
  wire n_54078;
  wire n_54079;
  wire n_54080;
  wire n_65172;
  wire n_93356;
  wire n_93638;
  wire n_124584;
  wire n_124605;
  wire n_124617;
  wire n_124618;
  wire n_124778;
  wire n_124789;
  wire n_124866;

  assign n_2 = clk;
  assign n_3 = rst_n;
  assign n_70 = cpu_test_strap;
  assign n_71 = cpu_test_reset_release;
  assign n_72 = cpu_test_step;
  assign n_37734 = frozen_state8;
  assign n_41228 = frozen_maint_mode;
  assign n_42867 = frozen_state1;

  sky130_fd_sc_hd__lpflow_inputiso0n_1 u_e2c1f49f3307 (.A(n_3), .SLEEP_B(n_37734), .X(n_37735)); // $abc$384164$blif$384164$118
  sky130_fd_sc_hd__clkbuf_1 u_94bd9f84ff87 (.A(n_37735), .X(n_39555)); // $abc$384164$blif$384164$119
  sky130_fd_sc_hd__nand2_1 u_208ac15dabbf (.A(n_41228), .B(n_39555), .Y(n_41229)); // $abc$384164$blif$384164$120
  sky130_fd_sc_hd__or2_2 u_387464994027 (.A(n_42867), .B(n_41229), .X(n_42868)); // $abc$384164$blif$384164$121
  sky130_fd_sc_hd__nand3_1 u_520da1fd5dc5 (.A(n_71), .B(n_54077), .C(n_72), .Y(n_54078)); // $abc$384164$blif$384164$126772
  sky130_fd_sc_hd__nand2_1 u_3e4238707118 (.A(n_54079), .B(n_54078), .Y(n_54080)); // $abc$384164$blif$384164$126773
  sky130_fd_sc_hd__inv_1 u_03d7ea3e7b58 (.A(n_54077), .Y(n_93356)); // $abc$384164$blif$384164$353
  sky130_fd_sc_hd__nand2_1 u_a8b8f80c8760 (.A(n_65172), .B(n_93638), .Y(n_124584)); // $abc$384164$blif$384164$5957
  sky130_fd_sc_hd__nor2_1 u_3834f996aaa5 (.A(n_124584), .B(n_42868), .Y(n_54079)); // $abc$384164$blif$384164$5958
  sky130_fd_sc_hd__nand2_1 u_e13ec3d6dc51 (.A(n_71), .B(n_54079), .Y(n_124605)); // $abc$384164$blif$384164$5959
  sky130_fd_sc_hd__a21oi_1 u_39eaa1a9f9e3 (.A1(n_93356), .A2(n_124617), .B1(n_124605), .Y(n_124618)); // $abc$384164$blif$384164$5960
  sky130_fd_sc_hd__inv_1 u_2934cedb59f1 (.A(n_70), .Y(n_124778)); // $abc$384164$blif$384164$5975
  sky130_fd_sc_hd__o21ai_0 u_551b3973558b (.A1(n_65172), .A2(n_124778), .B1(n_124584), .Y(n_124789)); // $abc$384164$blif$384164$5976
  sky130_fd_sc_hd__inv_1 u_a2b2a8f31713 (.A(n_2), .Y(n_124866)); // $abc$384164$blif$384164$5983
  sky130_fd_sc_hd__dfrtp_1 u_2c1a8047aab5 (.CLK(n_2), .D(1'b1), .Q(n_65172), .RESET_B(n_3)); // $auto$ff.cc:337:slice$237942
  sky130_fd_sc_hd__dfrtp_1 u_6973a168da4c (.CLK(n_2), .D(n_124618), .Q(n_54077), .RESET_B(n_3)); // $auto$ff.cc:337:slice$53541
  sky130_fd_sc_hd__dfrtp_1 u_f021a4d33e90 (.CLK(n_2), .D(n_124789), .Q(n_93638), .RESET_B(n_3)); // $auto$ff.cc:337:slice$53549
  sky130_fd_sc_hd__dfxtp_1 u_ef0c23dfcc3f (.CLK(n_124866), .D(n_54080), .Q(n_124617)); // $auto$ff.cc:337:slice$53584

  assign release_q = n_54077;
  assign mode_sampled = n_65172;
  assign strap_q = n_93638;
  assign gate_open = n_124617;
  assign cpu_clk_gated = clk & gate_open;
  assign test_active = mode_sampled & strap_q & frozen_maint_mode;
  assign maintenance_ready = frozen_state8 & ~frozen_state1;
  assign release_d = n_124618;
  assign mode_sampled_d = 1'b1;
  assign strap_d = n_124789;
  assign gate_open_d = n_54080;
endmodule
