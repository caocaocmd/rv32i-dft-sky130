`timescale 1ns/1ps
// Merged functional cell models; prefer exact Liberty-derived SCANCTRL8A models on overlaps.
module sky130_fd_sc_hd__a2111oi_0(A1, A2, B1, C1, D1, Y);
  input wire A1;
  input wire A2;
  input wire B1;
  input wire C1;
  input wire D1;
  output wire Y;
  assign Y = (!A1&!B1&!C1&!D1) | (!A2&!B1&!C1&!D1);
endmodule

module sky130_fd_sc_hd__a211o_1(A1, A2, B1, C1, X);
  input wire A1;
  input wire A2;
  input wire B1;
  input wire C1;
  output wire X;
  assign X = (A1&A2) | (B1) | (C1);
endmodule

module sky130_fd_sc_hd__a211oi_1(A1, A2, B1, C1, Y);
  input wire A1;
  input wire A2;
  input wire B1;
  input wire C1;
  output wire Y;
  assign Y = (!A1&!B1&!C1) | (!A2&!B1&!C1);
endmodule

module sky130_fd_sc_hd__a21o_1(A1, A2, B1, X);
  input wire A1;
  input wire A2;
  input wire B1;
  output wire X;
  assign X = (A1&A2) | (B1);
endmodule

module sky130_fd_sc_hd__a21oi_1(A1, A2, B1, Y);
  input wire A1;
  input wire A2;
  input wire B1;
  output wire Y;
  assign Y = (!A1&!B1) | (!A2&!B1);
endmodule

module sky130_fd_sc_hd__a221o_1(A1, A2, B1, B2, C1, X);
  input wire A1;
  input wire A2;
  input wire B1;
  input wire B2;
  input wire C1;
  output wire X;
  assign X = (B1&B2) | (A1&A2) | (C1);
endmodule

module sky130_fd_sc_hd__a221oi_1(A1, A2, B1, B2, C1, Y);
  input wire A1;
  input wire A2;
  input wire B1;
  input wire B2;
  input wire C1;
  output wire Y;
  assign Y = (!A1&!B1&!C1) | (!A1&!B2&!C1) | (!A2&!B1&!C1) | (!A2&!B2&!C1);
endmodule

module sky130_fd_sc_hd__a222oi_1(A1, A2, B1, B2, C1, C2, Y);
  input wire A1;
  input wire A2;
  input wire B1;
  input wire B2;
  input wire C1;
  input wire C2;
  output wire Y;
  assign Y = (!A1&!B1&!C1) | (!A1&!B1&!C2) | (!A1&!B2&!C1) | (!A2&!B1&!C1) | (!A1&!B2&!C2) | (!A2&!B1&!C2) | (!A2&!B2&!C1) | (!A2&!B2&!C2);
endmodule

module sky130_fd_sc_hd__a22oi_1(A1, A2, B1, B2, Y);
  input wire A1;
  input wire A2;
  input wire B1;
  input wire B2;
  output wire Y;
  assign Y = (!A1&!B1) | (!A1&!B2) | (!A2&!B1) | (!A2&!B2);
endmodule

module sky130_fd_sc_hd__a311oi_1(A1, A2, A3, B1, C1, Y);
  input wire A1;
  input wire A2;
  input wire A3;
  input wire B1;
  input wire C1;
  output wire Y;
  assign Y = (!A1&!B1&!C1) | (!A2&!B1&!C1) | (!A3&!B1&!C1);
endmodule

module sky130_fd_sc_hd__a31o_2(A1, A2, A3, B1, X);
  input wire A1;
  input wire A2;
  input wire A3;
  input wire B1;
  output wire X;
  assign X = (A1&A2&A3) | (B1);
endmodule

module sky130_fd_sc_hd__a31oi_1(A1, A2, A3, B1, Y);
  input wire A1;
  input wire A2;
  input wire A3;
  input wire B1;
  output wire Y;
  assign Y = (!A1&!B1) | (!A2&!B1) | (!A3&!B1);
endmodule

module sky130_fd_sc_hd__and3_1(A, B, C, X);
  input wire A;
  input wire B;
  input wire C;
  output wire X;
  assign X = (A&B&C);
endmodule

module sky130_fd_sc_hd__and4_1(A, B, C, D, X);
  input wire A;
  input wire B;
  input wire C;
  input wire D;
  output wire X;
  assign X = (A&B&C&D);
endmodule

module sky130_fd_sc_hd__and4b_1(A_N, B, C, D, X);
  input wire A_N;
  input wire B;
  input wire C;
  input wire D;
  output wire X;
  assign X = (!A_N&B&C&D);
endmodule

module sky130_fd_sc_hd__buf_2(A, X);
  input wire A;
  output wire X;
  assign X = (A);
endmodule

module sky130_fd_sc_hd__clkbuf_1(A, X);
  input wire A;
  output wire X;
  assign X = (A);
endmodule

module sky130_fd_sc_hd__inv_1(A, Y);
  input wire A;
  output wire Y;
  assign Y = (!A);
endmodule

module sky130_fd_sc_hd__lpflow_clkbufkapwr_1(A, X);
  input wire A;
  output wire X;
  assign X = (A);
endmodule

module sky130_fd_sc_hd__lpflow_inputiso0n_1(A, SLEEP_B, X);
  input wire A;
  input wire SLEEP_B;
  output wire X;
  assign X = (SLEEP_B&A);
endmodule

module sky130_fd_sc_hd__lpflow_isobufsrc_1(A, SLEEP, X);
  input wire A;
  input wire SLEEP;
  output wire X;
  assign X = (A&!SLEEP);
endmodule

module sky130_fd_sc_hd__maj3_1(A, B, C, X);
  input wire A;
  input wire B;
  input wire C;
  output wire X;
  assign X = (A&B) | (A&C) | (B&C);
endmodule

module sky130_fd_sc_hd__mux2_2(A0, A1, S, X);
  input wire A0;
  input wire A1;
  input wire S;
  output wire X;
  assign X = (A0&!S) | (A1&S);
endmodule

module sky130_fd_sc_hd__mux2i_1(A0, A1, S, Y);
  input wire A0;
  input wire A1;
  input wire S;
  output wire Y;
  assign Y = (!A0&!S) | (!A1&S);
endmodule

module sky130_fd_sc_hd__mux4_2(A0, A1, A2, A3, S0, S1, X);
  input wire A0;
  input wire A1;
  input wire A2;
  input wire A3;
  input wire S0;
  input wire S1;
  output wire X;
  assign X = (A0&!S0&!S1) | (A1&S0&!S1) | (A2&!S0&S1) | (A3&S0&S1);
endmodule

module sky130_fd_sc_hd__nand2_1(A, B, Y);
  input wire A;
  input wire B;
  output wire Y;
  assign Y = (!A) | (!B);
endmodule

module sky130_fd_sc_hd__nand2b_1(A_N, B, Y);
  input wire A_N;
  input wire B;
  output wire Y;
  assign Y = (A_N) | (!B);
endmodule

module sky130_fd_sc_hd__nand3_1(A, B, C, Y);
  input wire A;
  input wire B;
  input wire C;
  output wire Y;
  assign Y = (!A) | (!B) | (!C);
endmodule

module sky130_fd_sc_hd__nand3b_1(A_N, B, C, Y);
  input wire A_N;
  input wire B;
  input wire C;
  output wire Y;
  assign Y = (A_N) | (!B) | (!C);
endmodule

module sky130_fd_sc_hd__nand4_1(A, B, C, D, Y);
  input wire A;
  input wire B;
  input wire C;
  input wire D;
  output wire Y;
  assign Y = (!A) | (!B) | (!C) | (!D);
endmodule

module sky130_fd_sc_hd__nand4b_1(A_N, B, C, D, Y);
  input wire A_N;
  input wire B;
  input wire C;
  input wire D;
  output wire Y;
  assign Y = (A_N) | (!B) | (!C) | (!D);
endmodule

module sky130_fd_sc_hd__nor2_1(A, B, Y);
  input wire A;
  input wire B;
  output wire Y;
  assign Y = (!A&!B);
endmodule

module sky130_fd_sc_hd__nor2b_1(A, B_N, Y);
  input wire A;
  input wire B_N;
  output wire Y;
  assign Y = (!A&B_N);
endmodule

module sky130_fd_sc_hd__nor3_1(A, B, C, Y);
  input wire A;
  input wire B;
  input wire C;
  output wire Y;
  assign Y = (!A&!B&!C);
endmodule

module sky130_fd_sc_hd__nor3b_1(A, B, C_N, Y);
  input wire A;
  input wire B;
  input wire C_N;
  output wire Y;
  assign Y = (!A&!B&C_N);
endmodule

module sky130_fd_sc_hd__nor4_1(A, B, C, D, Y);
  input wire A;
  input wire B;
  input wire C;
  input wire D;
  output wire Y;
  assign Y = (!A&!B&!C&!D);
endmodule

module sky130_fd_sc_hd__nor4b_1(A, B, C, D_N, Y);
  input wire A;
  input wire B;
  input wire C;
  input wire D_N;
  output wire Y;
  assign Y = (!A&!B&!C&D_N);
endmodule

module sky130_fd_sc_hd__o2111ai_1(A1, A2, B1, C1, D1, Y);
  input wire A1;
  input wire A2;
  input wire B1;
  input wire C1;
  input wire D1;
  output wire Y;
  assign Y = (!A1&!A2) | (!B1) | (!C1) | (!D1);
endmodule

module sky130_fd_sc_hd__o21a_1(A1, A2, B1, X);
  input wire A1;
  input wire A2;
  input wire B1;
  output wire X;
  assign X = (A1&B1) | (A2&B1);
endmodule

module sky130_fd_sc_hd__o21ai_0(A1, A2, B1, Y);
  input wire A1;
  input wire A2;
  input wire B1;
  output wire Y;
  assign Y = (!A1&!A2) | (!B1);
endmodule

module sky130_fd_sc_hd__o21ai_1(A1, A2, B1, Y);
  input wire A1;
  input wire A2;
  input wire B1;
  output wire Y;
  assign Y = (!A1&!A2) | (!B1);
endmodule

module sky130_fd_sc_hd__o21ba_2(A1, A2, B1_N, X);
  input wire A1;
  input wire A2;
  input wire B1_N;
  output wire X;
  assign X = (A1&!B1_N) | (A2&!B1_N);
endmodule

module sky130_fd_sc_hd__o21bai_1(A1, A2, B1_N, Y);
  input wire A1;
  input wire A2;
  input wire B1_N;
  output wire Y;
  assign Y = (!A1&!A2) | (B1_N);
endmodule

module sky130_fd_sc_hd__o221ai_1(A1, A2, B1, B2, C1, Y);
  input wire A1;
  input wire A2;
  input wire B1;
  input wire B2;
  input wire C1;
  output wire Y;
  assign Y = (!B1&!B2) | (!A1&!A2) | (!C1);
endmodule

module sky130_fd_sc_hd__o22a_1(A1, A2, B1, B2, X);
  input wire A1;
  input wire A2;
  input wire B1;
  input wire B2;
  output wire X;
  assign X = (A1&B1) | (A2&B1) | (A1&B2) | (A2&B2);
endmodule

module sky130_fd_sc_hd__o22ai_1(A1, A2, B1, B2, Y);
  input wire A1;
  input wire A2;
  input wire B1;
  input wire B2;
  output wire Y;
  assign Y = (!B1&!B2) | (!A1&!A2);
endmodule

module sky130_fd_sc_hd__o2bb2ai_1(A1_N, A2_N, B1, B2, Y);
  input wire A1_N;
  input wire A2_N;
  input wire B1;
  input wire B2;
  output wire Y;
  assign Y = (!B1&!B2) | (A1_N&A2_N);
endmodule

module sky130_fd_sc_hd__o311ai_0(A1, A2, A3, B1, C1, Y);
  input wire A1;
  input wire A2;
  input wire A3;
  input wire B1;
  input wire C1;
  output wire Y;
  assign Y = (!A1&!A2&!A3) | (!B1) | (!C1);
endmodule

module sky130_fd_sc_hd__o31ai_1(A1, A2, A3, B1, Y);
  input wire A1;
  input wire A2;
  input wire A3;
  input wire B1;
  output wire Y;
  assign Y = (!A1&!A2&!A3) | (!B1);
endmodule

module sky130_fd_sc_hd__o41ai_1(A1, A2, A3, A4, B1, Y);
  input wire A1;
  input wire A2;
  input wire A3;
  input wire A4;
  input wire B1;
  output wire Y;
  assign Y = (!A1&!A2&!A3&!A4) | (!B1);
endmodule

module sky130_fd_sc_hd__or2_2(A, B, X);
  input wire A;
  input wire B;
  output wire X;
  assign X = (A) | (B);
endmodule

module sky130_fd_sc_hd__or3_1(A, B, C, X);
  input wire A;
  input wire B;
  input wire C;
  output wire X;
  assign X = (A) | (B) | (C);
endmodule

module sky130_fd_sc_hd__or3b_2(A, B, C_N, X);
  input wire A;
  input wire B;
  input wire C_N;
  output wire X;
  assign X = (A) | (B) | (!C_N);
endmodule

module sky130_fd_sc_hd__or4_1(A, B, C, D, X);
  input wire A;
  input wire B;
  input wire C;
  input wire D;
  output wire X;
  assign X = (A) | (B) | (C) | (D);
endmodule

module sky130_fd_sc_hd__or4b_2(A, B, C, D_N, X);
  input wire A;
  input wire B;
  input wire C;
  input wire D_N;
  output wire X;
  assign X = (A) | (B) | (C) | (!D_N);
endmodule

module sky130_fd_sc_hd__xnor2_1(A, B, Y);
  input wire A;
  input wire B;
  output wire Y;
  assign Y = (!A&!B) | (A&B);
endmodule

module sky130_fd_sc_hd__xor2_1(A, B, X);
  input wire A;
  input wire B;
  output wire X;
  assign X = (A&!B) | (!A&B);
endmodule

module sky130_fd_sc_hd__dfrtp_1 #(parameter INIT=1'b0) (input wire CLK, input wire D, input wire RESET_B, output reg Q);
  initial Q = INIT;
  always @(posedge CLK or negedge RESET_B) begin
    if (!RESET_B) Q <= 1'b0; else Q <= D;
  end
endmodule

module sky130_fd_sc_hd__edfxtp_1 #(parameter INIT=1'b0) (input wire CLK, input wire D, input wire DE, output reg Q);
  initial Q = INIT;
  always @(posedge CLK) begin
    if (DE) Q <= D;
  end
endmodule

module sky130_fd_sc_hd__dfstp_1 #(parameter INIT=1'b0) (input wire CLK, input wire D, input wire SET_B, output reg Q);
  initial Q = INIT;
  always @(posedge CLK or negedge SET_B) begin
    if (!SET_B) Q <= 1'b1; else Q <= D;
  end
endmodule

module sky130_fd_sc_hd__dfxtp_1(CLK, D, Q);
  input wire CLK;
  input wire D;
  output reg Q;
  always @(posedge CLK) Q <= D;
endmodule

module sky130_fd_sc_hd__a22o_1(A1, A2, B1, B2, X);
  input A1;
  wire A1;
  input A2;
  wire A2;
  input B1;
  wire B1;
  input B2;
  wire B2;
  output X;
  wire X;
  wire _0_;
  wire _1_;
  wire _2_;
  assign _0_ = B1 & B2;
  assign _1_ = A1 & A2;
  assign _2_ = _0_ | _1_;
  assign X = _2_;
endmodule

module sky130_fd_sc_hd__buf_1(A, X);
  input A;
  wire A;
  output X;
  wire X;
  assign X = A;
endmodule

module sky130_fd_sc_hd__and2_1(A, B, X);
  input A;
  wire A;
  input B;
  wire B;
  output X;
  wire X;
  wire _0_;
  assign _0_ = A & B;
  assign X = _0_;
endmodule

module sky130_fd_sc_hd__buf_4(A, X);
  input A;
  wire A;
  output X;
  wire X;
  assign X = A;
endmodule

module sky130_fd_sc_hd__sdfrtp_1(CLK, D, Q, RESET_B, SCD, SCE);
  input CLK;
  wire CLK;
  input D;
  wire D;
  output Q;
  wire Q;
  input RESET_B;
  wire RESET_B;
  input SCD;
  wire SCD;
  input SCE;
  wire SCE;
  reg _00_;
  wire _01_;
  wire _02_;
  wire _03_;
  wire _04_;
  wire _05_;
  reg IQ;
  wire IQ_N;
  assign _04_ = SCD & SCE;
  assign _03_ = D & _02_;
  assign _05_ = _03_ | _04_;
  assign IQ_N = ~_00_;
  always @(posedge CLK, posedge _01_)
    if (_01_) IQ <= 1'h0;
    else IQ <= _05_;
  always @(posedge CLK, posedge _01_)
    if (_01_) _00_ <= 1'h0;
    else _00_ <= _05_;
  assign _01_ = ~RESET_B;
  assign _02_ = ~SCE;
  assign Q = IQ;
endmodule

module sky130_fd_sc_hd__sdfstp_1(CLK, D, Q, SCD, SCE, SET_B);
  input CLK;
  wire CLK;
  input D;
  wire D;
  output Q;
  wire Q;
  input SCD;
  wire SCD;
  input SCE;
  wire SCE;
  input SET_B;
  wire SET_B;
  reg _00_;
  wire _01_;
  wire _02_;
  wire _03_;
  wire _04_;
  wire _05_;
  reg IQ;
  wire IQ_N;
  assign _03_ = D & _01_;
  assign _04_ = SCD & SCE;
  assign _05_ = _03_ | _04_;
  assign IQ_N = ~_00_;
  always @(posedge CLK, posedge _02_)
    if (_02_) IQ <= 1'h1;
    else IQ <= _05_;
  always @(posedge CLK, posedge _02_)
    if (_02_) _00_ <= 1'h1;
    else _00_ <= _05_;
  assign _01_ = ~SCE;
  assign _02_ = ~SET_B;
  assign Q = IQ;
endmodule

module sky130_fd_sc_hd__sedfxtp_1(CLK, D, Q, SCD, SCE, DE);
  input CLK;
  wire CLK;
  input D;
  wire D;
  output Q;
  wire Q;
  input SCD;
  wire SCD;
  input SCE;
  wire SCE;
  input DE;
  wire DE;
  reg _00_;
  wire _01_;
  wire _02_;
  wire _03_;
  wire _04_;
  wire _05_;
  wire _06_;
  wire _07_;
  wire _08_;
  wire _09_;
  wire _10_;
  reg IQ;
  wire IQ_N;
  assign _04_ = D & DE;
  assign _05_ = _04_ & _01_;
  assign _06_ = IQ & _02_;
  assign _07_ = _06_ & _03_;
  assign _08_ = SCD & SCE;
  assign _09_ = _05_ | _07_;
  assign _10_ = _09_ | _08_;
  assign IQ_N = ~_00_;
  always @(posedge CLK)
    IQ <= _10_;
  always @(posedge CLK)
    _00_ <= _10_;
  assign _01_ = ~SCE;
  assign _02_ = ~DE;
  assign _03_ = ~SCE;
  assign Q = IQ;
endmodule
