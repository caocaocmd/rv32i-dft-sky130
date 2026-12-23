// Educational TAP data path. IDCODE value is a simulation placeholder.
module ijtag_wrapper_tap_scanctrl3 #(
    parameter [31:0] IDCODE_VALUE = 32'h12345679
)(
    input wire tck, trst_n, tms, tdi,
    output reg tdo, tdo_oe,
    output wire [3:0] state,
    output reg [3:0] active_ir,
    input wire [7:0] pad_in, core_out,
    output wire [7:0] core_in, pad_out,
    input wire [23:0] instrument_status,
    output wire [23:0] instrument_control,
    output wire [2:0] sib_open,
    input wire wrapper_so,
    output wire select_wir, capture_wr, shift_wr, update_wr, wrapper_reset
);
    localparam [3:0] IDCODE=4'h1, EXTEST=4'h0, SAMPLE_PRELOAD=4'h2, ACCESS=4'h3;
    wire test_reset,run_idle,capture_dr,shift_dr,update_dr;
    wire capture_ir,shift_ir,update_ir;
    wire extest=(active_ir==EXTEST);
    wire bsr_sel=extest||(active_ir==SAMPLE_PRELOAD);
    wire access_sel=(active_ir==ACCESS);
    wire wrapper_sel=(active_ir==4'h4)||(active_ir==4'h5);
    assign select_wir=(active_ir==4'h4);
    assign capture_wr=wrapper_sel && capture_dr;
    assign shift_wr=wrapper_sel && shift_dr;
    assign update_wr=wrapper_sel && update_dr;
    assign wrapper_reset=test_reset;
    // SIB 0 is closest to TDO; SIB 2 is closest to TDI.
    wire [3:0] access_chain;
    assign access_chain[3]=tdi;
    wire sib_so=access_chain[0];
    genvar j;
    generate for(j=0;j<3;j=j+1) begin : g_instrument
      wire tdr_so, segment_in, segment_select;
      ijtag_sib u_sib(.tck(tck),.trst_n(trst_n),.test_reset(test_reset),
        .select(access_sel),.capture(capture_dr),.shift(shift_dr),.update(update_dr),
        .serial_in(access_chain[j+1]),.segment_out(tdr_so),.serial_out(access_chain[j]),
        .segment_in(segment_in),.segment_select(segment_select),.is_open(sib_open[j]));
      if (j == 2) begin : g_status_eco_tdr
        ijtag_tdr_status_eco u_tdr(
          .tck(tck), .trst_n(trst_n), .test_reset(test_reset),
          .select(segment_select), .capture(capture_dr), .shift(shift_dr), .update(update_dr),
          .serial_in(segment_in), .serial_out(tdr_so), .status(instrument_status[8*j+:8]),
          .control(instrument_control[8*j+:8]),
          .tap_state(state), .active_ir(active_ir), .sib_open(sib_open)
        );
      end else begin : g_standard_tdr
        ijtag_tdr u_tdr(.tck(tck),.trst_n(trst_n),.test_reset(test_reset),
          .select(segment_select),.capture(capture_dr),.shift(shift_dr),.update(update_dr),
          .serial_in(segment_in),.serial_out(tdr_so),.status(instrument_status[8*j+:8]),
          .control(instrument_control[8*j+:8]));
      end
    end endgenerate
    wire [16:0] chain;
    assign chain[16]=tdi;
    genvar i;
    generate for(i=0;i<8;i=i+1) begin : g_bsr
      jtag_boundary_cell #(.OUTPUT_CELL(0)) u_input(
        .tck(tck),.trst_n(trst_n),.capture(capture_dr&&bsr_sel),
        .shift(shift_dr&&bsr_sel),.update(update_dr&&bsr_sel),.extest(extest),
        .serial_in(chain[i+1]),.functional_in(pad_in[i]),.observed_pin(pad_in[i]),
        .serial_out(chain[i]),.functional_out(core_in[i]));
      jtag_boundary_cell #(.OUTPUT_CELL(1)) u_output(
        .tck(tck),.trst_n(trst_n),.capture(capture_dr&&bsr_sel),
        .shift(shift_dr&&bsr_sel),.update(update_dr&&bsr_sel),.extest(extest),
        .serial_in(chain[i+9]),.functional_in(core_out[i]),.observed_pin(pad_out[i]),
        .serial_out(chain[i+8]),.functional_out(pad_out[i]));
    end endgenerate
    jtag_tap_fsm u_fsm(.tck(tck),.trst_n(trst_n),.tms(tms),.state(state),
        .test_reset(test_reset),.run_idle(run_idle),.capture_dr(capture_dr),
        .shift_dr(shift_dr),.update_dr(update_dr),.capture_ir(capture_ir),
        .shift_ir(shift_ir),.update_ir(update_ir));
    reg [3:0] ir_shift;
    reg [31:0] id_shift;
    reg bypass_shift;
    // Capture and shift are based on the state BEFORE this rising edge.
    always @(posedge tck or negedge trst_n) begin
        if(!trst_n) begin ir_shift<=0;id_shift<=0;bypass_shift<=0;end
        else begin
            if(capture_ir) ir_shift<=4'b0001;
            else if(shift_ir) ir_shift<={tdi,ir_shift[3:1]};
            if(capture_dr) begin
                if(active_ir==IDCODE) id_shift<=IDCODE_VALUE;
                else if(!bsr_sel&&!access_sel&&!wrapper_sel) bypass_shift<=0;
            end else if(shift_dr) begin
                if(active_ir==IDCODE) id_shift<={tdi,id_shift[31:1]};
                else if(!bsr_sel&&!access_sel&&!wrapper_sel) bypass_shift<=tdi;
            end
        end
    end
    // Instruction changes only in Update-IR or Test-Logic-Reset.
    always @(negedge tck or negedge trst_n) begin
        if(!trst_n) active_ir<=IDCODE;
        else if(test_reset) active_ir<=IDCODE;
        else if(update_ir) active_ir<=ir_shift;
    end
    // Launch TDO at falling edge, sample at next rising edge.
    // Explicit OE; integration may connect this to the pad tristate.
    always @(negedge tck or negedge trst_n) begin
        if(!trst_n) begin tdo<=0;tdo_oe<=0;end
        else begin
            tdo_oe<=shift_ir||shift_dr;
            if(shift_ir) tdo<=ir_shift[0];
            else if(shift_dr) tdo<=(active_ir==IDCODE)?id_shift[0]:(bsr_sel?chain[0]:(access_sel?sib_so:(wrapper_sel?wrapper_so:bypass_shift)));
            else tdo<=0;
        end
    end
endmodule
