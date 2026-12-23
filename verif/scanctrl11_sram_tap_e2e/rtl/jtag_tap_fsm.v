module jtag_tap_fsm (
    input wire tck, trst_n, tms,
    output reg [3:0] state,
    output wire test_reset, run_idle,
    output wire capture_dr, shift_dr, update_dr,
    output wire capture_ir, shift_ir, update_ir
);
    localparam [3:0] TLR=0, IDLE=1, SEL_DR=2, CAP_DR=3,
        SH_DR=4, EX1_DR=5, PAU_DR=6, EX2_DR=7, UP_DR=8,
        SEL_IR=9, CAP_IR=10, SH_IR=11, EX1_IR=12,
        PAU_IR=13, EX2_IR=14, UP_IR=15;
    reg [3:0] next_state;
    always @* begin
        case (state)
            TLR:    next_state = tms ? TLR : IDLE;
            IDLE:   next_state = tms ? SEL_DR : IDLE;
            SEL_DR: next_state = tms ? SEL_IR : CAP_DR;
            CAP_DR: next_state = tms ? EX1_DR : SH_DR;
            SH_DR:  next_state = tms ? EX1_DR : SH_DR;
            EX1_DR: next_state = tms ? UP_DR : PAU_DR;
            PAU_DR: next_state = tms ? EX2_DR : PAU_DR;
            EX2_DR: next_state = tms ? UP_DR : SH_DR;
            UP_DR:  next_state = tms ? SEL_DR : IDLE;
            SEL_IR: next_state = tms ? TLR : CAP_IR;
            CAP_IR: next_state = tms ? EX1_IR : SH_IR;
            SH_IR:  next_state = tms ? EX1_IR : SH_IR;
            EX1_IR: next_state = tms ? UP_IR : PAU_IR;
            PAU_IR: next_state = tms ? EX2_IR : PAU_IR;
            EX2_IR: next_state = tms ? UP_IR : SH_IR;
            UP_IR:  next_state = tms ? SEL_DR : IDLE;
            default: next_state = TLR;
        endcase
    end
    always @(posedge tck or negedge trst_n) begin
        if (!trst_n) state <= TLR;
        else state <= next_state;
    end
    // Current-state levels, NOT entry pulses. Consumers capture/shift on
    // rising TCK in Capture/Shift; update latches on falling TCK in Update.
    assign test_reset = (state == TLR);
    assign run_idle = (state == IDLE);
    assign capture_dr = (state == CAP_DR);
    assign shift_dr = (state == SH_DR);
    assign update_dr = (state == UP_DR);
    assign capture_ir = (state == CAP_IR);
    assign shift_ir = (state == SH_IR);
    assign update_ir = (state == UP_IR);
endmodule
