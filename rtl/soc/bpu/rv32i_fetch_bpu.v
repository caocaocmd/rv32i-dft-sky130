`timescale 1ns/1ps
// One-outstanding instruction fetch, separated request/response channels.
// Protocol:
//   request accepted when req_valid && req_ready at a rising clock edge;
//   a response cannot be returned in the same cycle as its request handshake;
//   exactly one response is eventually returned per accepted request;
//   request fields remain stable until their handshake completes;
//   response fields remain stable while rsp_valid && !rsp_ready.
// Redirect never cancels an accepted request. Old response is drained and dropped.
module rv32i_fetch_bpu #(
    parameter [31:0] RESET_PC = 32'h0000_0000,
    parameter integer PHT_INDEX_BITS = 8,
    parameter PRED_PIPELINED = 1'b0
)(
    input  wire        clk,
    input  wire        rst_n,
    // Request channel -> instruction memory
    output wire        i_req_valid,
    input  wire        i_req_ready,
    output wire [31:0] i_req_addr,
    // Response channel <- instruction memory
    input  wire        i_rsp_valid,
    output wire        i_rsp_ready,
    input  wire [31:0] i_rsp_data,
    input  wire        i_rsp_err,
    // Output to the following pipeline stage
    output wire        fetch_valid,
    input  wire        fetch_ready,
    output wire [31:0] fetch_pc,
    output wire [31:0] fetch_instr,
    output wire        fetch_error,
    // Async: sample prediction on req handshake.
    // Pipelined: predictor snapshots state on req handshake and holds result
    // through response handshake. Earliest response is the following edge.
    input  wire [31:0] predict_next_pc,
    input  wire [PHT_INDEX_BITS-1:0] predict_index,
    input  wire predict_taken, predict_direction, predict_hit,
    output wire [31:0] fetch_pred_next_pc,
    output wire [PHT_INDEX_BITS-1:0] fetch_pred_index,
    output wire fetch_pred_taken, fetch_pred_direction, fetch_pred_hit,
    // EX-stage redirect; has priority over consuming a buffered instruction
    input  wire        redirect_valid,
    input  wire [31:0] redirect_pc
);
    localparam [1:0] S_REQ   = 2'd0;
    localparam [1:0] S_WAIT  = 2'd1;
    localparam [1:0] S_HOLD  = 2'd2;
    localparam [1:0] S_DRAIN = 2'd3;

    reg [1:0]  state;
    reg [31:0] req_pc;
    reg [31:0] inflight_pc;
    reg [31:0] held_pc;
    reg [31:0] held_instr;
    reg        held_error;
    reg [31:0] inflight_pred_next, held_pred_next;
    reg [PHT_INDEX_BITS-1:0] inflight_pred_index, held_pred_index;
    reg [2:0] inflight_pred_flags, held_pred_flags;
    reg        redirect_pending;
    reg [31:0] redirect_saved_pc;

    assign i_req_valid = rst_n && (state == S_REQ);
    assign i_req_addr  = req_pc;
    assign i_rsp_ready = rst_n && ((state == S_WAIT) || (state == S_DRAIN));

    // Kill a buffered wrong-path instruction immediately on redirect.
    assign fetch_valid = rst_n && (state == S_HOLD) && !redirect_valid;
    assign fetch_pc    = held_pc;
    assign fetch_instr = held_instr;
    assign fetch_error = held_error;
    assign fetch_pred_next_pc = held_pred_next;
    assign fetch_pred_index = held_pred_index;
    assign {fetch_pred_taken,fetch_pred_direction,fetch_pred_hit} = held_pred_flags;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_REQ;
            req_pc <= RESET_PC;
            inflight_pc <= RESET_PC;
            held_pc <= RESET_PC;
            held_instr <= 32'h0000_0013;
            held_error <= 1'b0;
            inflight_pred_next <= RESET_PC + 32'd4;
            held_pred_next <= RESET_PC + 32'd4;
            inflight_pred_index <= 0; held_pred_index <= 0;
            inflight_pred_flags <= 0; held_pred_flags <= 0;
            redirect_pending <= 1'b0;
            redirect_saved_pc <= RESET_PC;
        end else begin
            case (state)
                S_REQ: begin
                    // A pending request cannot be retracted: hold its address
                    // until accepted, even if a redirect is signaled.
                    if (redirect_valid) begin
                        redirect_pending <= 1'b1;
                        redirect_saved_pc <= redirect_pc;
                    end
                    if (i_req_ready) begin
                        inflight_pc <= req_pc;
                        // Prediction can change while blocked; only this
                        // sampled metadata belongs to the accepted request.
                        if (!PRED_PIPELINED) begin
                            inflight_pred_next <= predict_next_pc;
                            inflight_pred_index <= predict_index;
                            inflight_pred_flags <= {predict_taken,predict_direction,predict_hit};
                        end
                        if (redirect_pending || redirect_valid)
                            state <= S_DRAIN;
                        else
                            state <= S_WAIT;
                    end
                end

                S_WAIT: begin
                    if (redirect_valid) begin
                        // Response accepted in this cycle can be dropped now.
                        if (i_rsp_valid) begin
                            req_pc <= redirect_pc;
                            redirect_pending <= 1'b0;
                            state <= S_REQ;
                        end else begin
                            redirect_pending <= 1'b1;
                            redirect_saved_pc <= redirect_pc;
                            state <= S_DRAIN;
                        end
                    end else if (i_rsp_valid) begin
                        held_pc <= inflight_pc;
                        held_instr <= i_rsp_data;
                        held_error <= i_rsp_err;
                        held_pred_next <= PRED_PIPELINED ? predict_next_pc : inflight_pred_next;
                        held_pred_index <= PRED_PIPELINED ? predict_index : inflight_pred_index;
                        held_pred_flags <= PRED_PIPELINED ?
                            {predict_taken,predict_direction,predict_hit} : inflight_pred_flags;
                        state <= S_HOLD;
                    end
                end

                S_DRAIN: begin
                    if (redirect_valid)
                        redirect_saved_pc <= redirect_pc;
                    if (i_rsp_valid) begin
                        // Old, already-accepted response is consumed but not
                        // delivered to the pipeline.
                        req_pc <= redirect_valid ? redirect_pc : redirect_saved_pc;
                        redirect_pending <= 1'b0;
                        state <= S_REQ;
                    end
                end

                S_HOLD: begin
                    if (redirect_valid) begin
                        req_pc <= redirect_pc;
                        redirect_pending <= 1'b0;
                        state <= S_REQ;
                    end else if (fetch_ready) begin
                        req_pc <= held_pred_next;
                        state <= S_REQ;
                    end
                end
                default: state <= S_REQ;
            endcase
        end
    end
endmodule
