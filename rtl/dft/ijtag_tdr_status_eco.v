`timescale 1ns/1ps
// SCANCTRL3 local ECO TDR slice.
// Upper byte: actual 31-cell Liberty-derived D cone + DFRTP functional models.
// Lower byte/control Update behavior: same sequential behavior as frozen ijtag_tdr.
module ijtag_tdr_status_eco (
    input  wire       tck,
    input  wire       trst_n,
    input  wire       test_reset,
    input  wire       select,
    input  wire       capture,
    input  wire       shift,
    input  wire       update,
    input  wire       serial_in,
    input  wire [7:0] status,
    input  wire [3:0] tap_state,
    input  wire [3:0] active_ir,
    input  wire [2:0] sib_open,
    output wire       serial_out,
    output reg  [7:0] control
);
    reg  [7:0] control_shift;
    wire [7:0] status_q;
    wire [7:0] old_d;
    wire [7:0] new_d;

    cut u_status_d_cone (
        .tap_state(tap_state),
        .active_ir(active_ir),
        .sib_open(sib_open),
        .q(status_q),
        .scan_status(status),
        .tdi(serial_in),
        .old_d(old_d),
        .new_d(new_d)
    );

    genvar i;
    generate
        for (i = 0; i < 8; i = i + 1) begin : g_status_ff
            sky130_fd_sc_hd__dfrtp_1 u_status_ff (
                .CLK(tck),
                .D(new_d[i]),
                .Q(status_q[i]),
                .RESET_B(trst_n)
            );
        end
    endgenerate

    assign serial_out = control_shift[0];

    // Lower byte of the 16-bit TDR shift register.
    // The upper byte is the eight DFRTP instances above.
    always @(posedge tck or negedge trst_n) begin
        if (!trst_n)
            control_shift <= 8'h00;
        else if (test_reset)
            control_shift <= 8'h00;
        else if (select && capture)
            control_shift <= control;
        else if (select && shift)
            control_shift <= {status_q[0], control_shift[7:1]};
    end

    // Update-DR commits the low byte to the instrument control output.
    always @(negedge tck or negedge trst_n) begin
        if (!trst_n)
            control <= 8'h00;
        else if (test_reset)
            control <= 8'h00;
        else if (select && update)
            control <= control_shift;
    end
endmodule
