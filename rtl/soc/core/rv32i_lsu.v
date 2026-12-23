
`timescale 1ns/1ps

// RV32I Load/Store Unit
//
// Supported instructions:
// LB, LH, LW, LBU, LHU
// SB, SH, SW
//
// Features:
// 1. CPU-side valid/ready interface.
// 2. Data-memory valid/ready interface.
// 3. Byte lane selection and write strobes.
// 4. Signed and unsigned load extension.
// 5. Misaligned access detection.
// 6. Access fault reporting.
// 7. Illegal memory funct3 detection.
// 8. One outstanding transaction.
//
// Address contract:
// - CPU supplies byte address.
// - LSU aligns the address before sending it to DMEM Adapter.
// - LSU handles byte offsets.
// - DMEM Adapter returns a complete 32-bit word.

module rv32i_lsu (

    input  wire        clk,
    input  wire        rst_n,

    // ================================================
    // CPU request interface
    // ================================================

    input  wire        req_valid,
    output wire        req_ready,

    input  wire [31:0] req_addr,
    input  wire        req_write,
    input  wire [2:0]  req_funct3,
    input  wire [31:0] req_wdata,
    input  wire [31:0] req_instr,

    // ================================================
    // CPU response interface
    // ================================================

    output wire        rsp_valid,
    input  wire        rsp_ready,

    output wire [31:0] rsp_rdata,
    output wire        rsp_err,
    output wire [3:0]  rsp_cause,
    output wire [31:0] rsp_tval,

    // ================================================
    // DMEM Adapter request interface
    // ================================================

    output wire        dmem_req_valid,
    input  wire        dmem_req_ready,

    output wire [31:0] dmem_req_addr,
    output wire        dmem_req_write,
    output wire [31:0] dmem_req_wdata,
    output wire [3:0]  dmem_req_wstrb,

    // ================================================
    // DMEM Adapter response interface
    // ================================================

    input  wire        dmem_rsp_valid,
    output wire        dmem_rsp_ready,

    input  wire [31:0] dmem_rsp_rdata,
    input  wire        dmem_rsp_err
);

    // ================================================
    // Exception causes (RISC-V machine exception codes)
    // ================================================

    localparam [3:0] CAUSE_ILLEGAL_INSTR = 4'd2;

    localparam [3:0] CAUSE_LOAD_MISALIGNED = 4'd4;
    localparam [3:0] CAUSE_LOAD_ACCESS    = 4'd5;

    localparam [3:0] CAUSE_STORE_MISALIGNED = 4'd6;
    localparam [3:0] CAUSE_STORE_ACCESS    = 4'd7;

    // ================================================
    // FSM
    // ================================================

    localparam [1:0] ST_IDLE     = 2'd0;
    localparam [1:0] ST_MEM_REQ  = 2'd1;
    localparam [1:0] ST_MEM_WAIT = 2'd2;
    localparam [1:0] ST_RESP     = 2'd3;

    reg [1:0] state;

    // ================================================
    // Latched request information
    // ================================================

    reg [31:0] addr_q;
    reg [2:0]  funct3_q;
    reg        write_q;

    reg [31:0] store_data_q;
    reg [3:0]  store_strb_q;

    // ================================================
    // Response registers
    // ================================================

    reg [31:0] rsp_rdata_q;
    reg        rsp_err_q;
    reg [3:0]  rsp_cause_q;
    reg [31:0] rsp_tval_q;

    // ================================================
    // CPU request handshake
    // ================================================

    wire req_fire;

    assign req_ready =
        rst_n && (state == ST_IDLE);

    assign req_fire =
        req_valid && req_ready;

    // ================================================
    // Instruction type checking
    // ================================================

    wire req_funct3_valid;

    assign req_funct3_valid =
        req_write ?
        (
            (req_funct3 == 3'b000) ||
            (req_funct3 == 3'b001) ||
            (req_funct3 == 3'b010)
        ) :
        (
            (req_funct3 == 3'b000) ||
            (req_funct3 == 3'b001) ||
            (req_funct3 == 3'b010) ||
            (req_funct3 == 3'b100) ||
            (req_funct3 == 3'b101)
        );

    // ================================================
    // Alignment checking
    // ================================================

    wire req_misaligned;

    assign req_misaligned =
        (
            ((req_funct3 == 3'b001) ||
             (req_funct3 == 3'b101))
            && req_addr[0]
        )
        ||
        (
            (req_funct3 == 3'b010)
            && (req_addr[1:0] != 2'b00)
        );

    // ================================================
    // Store byte lane generation
    // ================================================

    reg [3:0] req_wstrb_calc;

    always @(*) begin

        case (req_funct3)

            3'b000:
                req_wstrb_calc = 4'b0001 << req_addr[1:0];

            3'b001:
                req_wstrb_calc = 4'b0011 << req_addr[1:0];

            3'b010:
                req_wstrb_calc = 4'b1111;

            default:
                req_wstrb_calc = 4'b0000;

        endcase

    end

    wire [4:0] req_shift;

    assign req_shift = {req_addr[1:0], 3'b000};

    wire [31:0] shifted_store_data;

    assign shifted_store_data =
        req_wdata << req_shift;

    // ================================================
    // DMEM Adapter request interface
    // ================================================

    wire dmem_req_fire;

    assign dmem_req_valid =
        rst_n && (state == ST_MEM_REQ);

    assign dmem_req_fire =
        dmem_req_valid && dmem_req_ready;

    // Convert byte address into aligned word address.
    assign dmem_req_addr =
        {addr_q[31:2], 2'b00};

    assign dmem_req_write =
        write_q;

    assign dmem_req_wdata =
        store_data_q;

    assign dmem_req_wstrb =
        store_strb_q;

    // ================================================
    // DMEM Adapter response interface
    // ================================================

    wire dmem_rsp_fire;

    assign dmem_rsp_ready =
        rst_n && (state == ST_MEM_WAIT);

    assign dmem_rsp_fire =
        dmem_rsp_valid && dmem_rsp_ready;

    // ================================================
    // Load data extraction
    // ================================================

    wire [4:0] load_shift;

    assign load_shift = {addr_q[1:0], 3'b000};

    wire [31:0] shifted_load_data;

    assign shifted_load_data =
        dmem_rsp_rdata >> load_shift;

    reg [31:0] load_result;

    always @(*) begin

        case (funct3_q)

            // LB
            3'b000:
                load_result =
                    {{24{shifted_load_data[7]}},
                     shifted_load_data[7:0]};

            // LH
            3'b001:
                load_result =
                    {{16{shifted_load_data[15]}},
                     shifted_load_data[15:0]};

            // LW
            3'b010:
                load_result = shifted_load_data;

            // LBU
            3'b100:
                load_result =
                    {24'b0, shifted_load_data[7:0]};

            // LHU
            3'b101:
                load_result =
                    {16'b0, shifted_load_data[15:0]};

            default:
                load_result = 32'd0;

        endcase

    end

    // ================================================
    // CPU response interface
    // ================================================

    assign rsp_valid =
        rst_n && (state == ST_RESP);

    assign rsp_rdata =
        rsp_rdata_q;

    assign rsp_err =
        rsp_valid && rsp_err_q;

    assign rsp_cause =
        rsp_cause_q;

    assign rsp_tval =
        rsp_tval_q;

    // ================================================
    // Main FSM
    // ================================================

    always @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            state <= ST_IDLE;

            addr_q <= 32'd0;
            funct3_q <= 3'd0;
            write_q <= 1'b0;

            store_data_q <= 32'd0;
            store_strb_q <= 4'd0;

            rsp_rdata_q <= 32'd0;
            rsp_err_q <= 1'b0;
            rsp_cause_q <= 4'd0;
            rsp_tval_q <= 32'd0;

        end else begin

            case (state)

                // ====================================
                // IDLE
                // ====================================

                ST_IDLE: begin

                    if (req_fire) begin

                        // Invalid memory instruction.
                        if (!req_funct3_valid) begin

                            rsp_rdata_q <= 32'd0;
                            rsp_err_q <= 1'b1;

                            rsp_cause_q <=
                                CAUSE_ILLEGAL_INSTR;

                            rsp_tval_q <= req_instr;

                            state <= ST_RESP;

                        end

                        // Misaligned access.
                        else if (req_misaligned) begin

                            rsp_rdata_q <= 32'd0;
                            rsp_err_q <= 1'b1;

                            rsp_cause_q <= req_write ?
                                CAUSE_STORE_MISALIGNED :
                                CAUSE_LOAD_MISALIGNED;

                            rsp_tval_q <= req_addr;

                            state <= ST_RESP;

                        end

                        // Normal memory request.
                        else begin

                            addr_q <= req_addr;
                            funct3_q <= req_funct3;
                            write_q <= req_write;

                            store_data_q <=
                                req_write ?
                                shifted_store_data :
                                32'd0;

                            store_strb_q <=
                                req_write ?
                                req_wstrb_calc :
                                4'd0;

                            state <= ST_MEM_REQ;

                        end

                    end

                end

                // ====================================
                // Send request to DMEM Adapter
                // ====================================

                ST_MEM_REQ: begin

                    if (dmem_req_fire) begin

                        state <= ST_MEM_WAIT;

                    end

                end

                // ====================================
                // Wait for memory response
                // ====================================

                ST_MEM_WAIT: begin

                    if (dmem_rsp_fire) begin

                        if (dmem_rsp_err) begin

                            rsp_rdata_q <= 32'd0;
                            rsp_err_q <= 1'b1;

                            rsp_cause_q <= write_q ?
                                CAUSE_STORE_ACCESS :
                                CAUSE_LOAD_ACCESS;

                            rsp_tval_q <= addr_q;

                        end

                        else begin

                            rsp_err_q <= 1'b0;
                            rsp_cause_q <= 4'd0;
                            rsp_tval_q <= 32'd0;

                            if (write_q) begin

                                rsp_rdata_q <= 32'd0;

                            end else begin

                                rsp_rdata_q <= load_result;

                            end

                        end

                        state <= ST_RESP;

                    end

                end

                // ====================================
                // CPU response
                // ====================================

                ST_RESP: begin

                    if (rsp_ready) begin

                        rsp_err_q <= 1'b0;
                        rsp_cause_q <= 4'd0;
                        rsp_tval_q <= 32'd0;

                        state <= ST_IDLE;

                    end

                end

                // ====================================
                // Recovery
                // ====================================

                default: begin

                    state <= ST_IDLE;

                    rsp_err_q <= 1'b0;
                    rsp_cause_q <= 4'd0;
                    rsp_tval_q <= 32'd0;

                end

            endcase

        end

    end

endmodule
