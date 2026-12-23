`timescale 1ns/1ps
// RV32I machine-mode CSR subset, independent of the pipeline.
// CSR reads/legality are combinational. Writes take effect only at commit.
// The future precise-trap controller owns trap_enter, mret_valid and retire_valid.
// IRQ inputs must already be synchronized to clk by the platform.
module rv32i_csr #(
    parameter [31:0] TRAP_VECTOR_RESET = 32'h00000100,
    parameter [31:0] HART_ID = 32'd0
)(
    input  wire        clk,
    input  wire        rst_n,

    input  wire        csr_valid,
    input  wire        csr_commit,
    input  wire [11:0] csr_addr,
    input  wire [2:0]  csr_funct3,
    // Raw instruction bits [19:15] (rs1 index or zimm).
    input  wire [4:0]  csr_src_field,
    input  wire [31:0] csr_rs1_value,
    output reg  [31:0] csr_rdata,
    output wire        csr_illegal,

    // Committed trap/return events, supplied by precise-trap control.
    input  wire        trap_enter,
    input  wire [31:0] trap_pc,
    input  wire [31:0] trap_cause,
    input  wire [31:0] trap_tval,
    output wire [31:0] trap_vector,
    input  wire        mret_valid,
    output wire [31:0] mret_pc,

    // Level-sensitive raw pending inputs. No interrupt is taken here.
    input  wire        irq_software,
    input  wire        irq_timer,
    input  wire        irq_external,
    output wire        irq_pending,
    output reg  [31:0] irq_cause,

    // One pulse per successfully retired instruction (including MRET).
    input  wire        retire_valid
);

    localparam [11:0] CSR_MSTATUS       = 12'h300;
    localparam [11:0] CSR_MISA          = 12'h301;
    localparam [11:0] CSR_MIE           = 12'h304;
    localparam [11:0] CSR_MTVEC         = 12'h305;
    localparam [11:0] CSR_MSTATUSH      = 12'h310;
    localparam [11:0] CSR_MCOUNTINHIBIT = 12'h320;
    localparam [11:0] CSR_MSCRATCH      = 12'h340;
    localparam [11:0] CSR_MEPC          = 12'h341;
    localparam [11:0] CSR_MCAUSE        = 12'h342;
    localparam [11:0] CSR_MTVAL         = 12'h343;
    localparam [11:0] CSR_MIP           = 12'h344;
    localparam [11:0] CSR_MCYCLE        = 12'hB00;
    localparam [11:0] CSR_MINSTRET      = 12'hB02;
    localparam [11:0] CSR_MCYCLEH       = 12'hB80;
    localparam [11:0] CSR_MINSTRETH     = 12'hB82;
    localparam [11:0] CSR_MVENDORID     = 12'hF11;
    localparam [11:0] CSR_MARCHID       = 12'hF12;
    localparam [11:0] CSR_MIMPID        = 12'hF13;
    localparam [11:0] CSR_MHARTID       = 12'hF14;
    localparam [11:0] CSR_MCONFIGPTR    = 12'hF15;

    // M-mode only: MPP=11, unsupported status bits read zero.
    reg mstatus_mie, mstatus_mpie;
    wire [31:0] mstatus_value = 32'h00001800 |
                               (mstatus_mie ? 32'h00000008 : 32'd0) |
                               (mstatus_mpie ? 32'h00000080 : 32'd0);
    // Only the three standard M-mode interrupt enable bits are implemented.
    reg [31:0] mie_q;
    wire [31:0] mip_value = (irq_external ? 32'h00000800 : 32'd0) |
                            (irq_timer    ? 32'h00000080 : 32'd0) |
                            (irq_software ? 32'h00000008 : 32'd0);
    wire [31:0] irq_enabled = mie_q & mip_value;
    assign irq_pending = rst_n && mstatus_mie && (|irq_enabled);
    always @(*) begin
        irq_cause = 32'd0;
        if (irq_pending) begin
            // Standard fixed priority: MEI > MSI > MTI.
            if (irq_enabled[11]) irq_cause = 32'h8000000B;
            else if (irq_enabled[3]) irq_cause = 32'h80000003;
            else if (irq_enabled[7]) irq_cause = 32'h80000007;
        end
    end

    reg [31:0] mtvec_q, mscratch_q, mepc_q, mcause_q, mtval_q;
    assign trap_vector = mtvec_q; // Direct mode only.
    assign mret_pc = mepc_q;
    reg [63:0] mcycle_q, minstret_q;
    reg inhibit_cy, inhibit_ir;

    // Decode the implemented CSR address space. All reads have no side effects.
    reg known_addr;
    always @(*) begin
        known_addr = 1'b1;
        csr_rdata = 32'd0;
        case (csr_addr)
            CSR_MSTATUS:       csr_rdata = mstatus_value;
            CSR_MISA:          csr_rdata = 32'h40000100; // RV32, I
            CSR_MIE:           csr_rdata = mie_q;
            CSR_MTVEC:         csr_rdata = mtvec_q;
            CSR_MSTATUSH:      csr_rdata = 32'd0;
            CSR_MCOUNTINHIBIT: csr_rdata = {29'd0,inhibit_ir,1'b0,inhibit_cy};
            CSR_MSCRATCH:      csr_rdata = mscratch_q;
            CSR_MEPC:          csr_rdata = mepc_q;
            CSR_MCAUSE:        csr_rdata = mcause_q;
            CSR_MTVAL:         csr_rdata = mtval_q;
            CSR_MIP:           csr_rdata = mip_value;
            CSR_MCYCLE:        csr_rdata = mcycle_q[31:0];
            CSR_MCYCLEH:       csr_rdata = mcycle_q[63:32];
            CSR_MINSTRET:      csr_rdata = minstret_q[31:0];
            CSR_MINSTRETH:     csr_rdata = minstret_q[63:32];
            CSR_MVENDORID,
            CSR_MARCHID,
            CSR_MIMPID,
            CSR_MCONFIGPTR:    csr_rdata = 32'd0;
            CSR_MHARTID:       csr_rdata = HART_ID;
            default: begin
                known_addr = 1'b0;
                csr_rdata = 32'd0;
            end
        endcase
    end

    // All six Zicsr operations. For set/clear, the *encoded* source
    // field being zero suppresses the write, not its runtime value.
    wire [31:0] csr_operand = csr_funct3[2] ? {27'd0,csr_src_field} :
                             (csr_src_field == 5'd0 ? 32'd0 : csr_rs1_value);
    reg op_valid, write_intent;
    reg [31:0] write_value;
    always @(*) begin
        op_valid = 1'b1;
        write_intent = 1'b0;
        write_value = csr_rdata;
        case (csr_funct3)
            3'b001, 3'b101: begin // CSRRW / CSRRWI
                write_intent = 1'b1;
                write_value = csr_operand;
            end
            3'b010, 3'b110: begin // CSRRS / CSRRSI
                write_intent = (csr_src_field != 0);
                write_value = csr_rdata | csr_operand;
            end
            3'b011, 3'b111: begin // CSRRC / CSRRCI
                write_intent = (csr_src_field != 0);
                write_value = csr_rdata & ~csr_operand;
            end
            default: op_valid = 1'b0;
        endcase
    end

    // Address bits [11:10]=11 identify read-only CSR addresses.
    // misa/mstatush/mip are legal addresses with fixed/read-only fields;
    // writing those addresses is legal, but their fixed fields do not change.
    assign csr_illegal = csr_valid &&
                         (!known_addr || !op_valid ||
                         ((csr_addr[11:10] == 2'b11) && write_intent));
    wire csr_write_fire = rst_n && csr_valid && csr_commit &&
                          !csr_illegal && write_intent &&
                          !trap_enter && !mret_valid;

    // Control state: trap > return > CSR commit.
    // Trap and MRET should be mutually exclusive in the core.
    wire unused_trap_pc_lsb = &{1'b0, trap_pc[1:0]};
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mstatus_mie  <= 1'b0;
            mstatus_mpie <= 1'b0;
            mtvec_q      <= TRAP_VECTOR_RESET & 32'hFFFFFFFC;
            mie_q        <= 32'd0;
            mscratch_q   <= 32'd0;
            mepc_q       <= 32'd0;
            mcause_q     <= 32'd0;
            mtval_q      <= 32'd0;
            inhibit_cy   <= 1'b0;
            inhibit_ir   <= 1'b0;
        end else if (trap_enter) begin
            mstatus_mpie <= mstatus_mie;
            mstatus_mie  <= 1'b0;
            mepc_q       <= trap_pc & 32'hFFFFFFFC;
            mcause_q     <= trap_cause;
            mtval_q      <= trap_tval;
        end else if (mret_valid) begin
            mstatus_mie  <= mstatus_mpie;
            mstatus_mpie <= 1'b1;
        end else if (csr_write_fire) begin
            case (csr_addr)
                CSR_MSTATUS: begin
                    mstatus_mie  <= write_value[3];
                    mstatus_mpie <= write_value[7];
                end
                CSR_MIE:           mie_q      <= write_value & 32'h00000888;
                CSR_MTVEC:         mtvec_q    <= write_value & 32'hFFFFFFFC;
                CSR_MEPC:          mepc_q     <= write_value & 32'hFFFFFFFC;
                CSR_MSCRATCH:      mscratch_q <= write_value;
                CSR_MCAUSE:        mcause_q   <= write_value;
                CSR_MTVAL:         mtval_q    <= write_value;
                CSR_MCOUNTINHIBIT: begin
                    inhibit_cy <= write_value[0];
                    inhibit_ir <= write_value[2];
                end
                default: begin end // Including constant CSR fields and counters.
            endcase
        end
    end

    // Counter writes take precedence over automatic increments.
    // RV32 accesses the two halves independently; carry propagates on increment.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mcycle_q   <= 64'd0;
            minstret_q <= 64'd0;
        end else begin
            if (csr_write_fire && csr_addr == CSR_MCYCLE)
                mcycle_q[31:0] <= write_value;
            else if (csr_write_fire && csr_addr == CSR_MCYCLEH)
                mcycle_q[63:32] <= write_value;
            else if (!inhibit_cy)
                mcycle_q <= mcycle_q + 64'd1;

            if (csr_write_fire && csr_addr == CSR_MINSTRET)
                minstret_q[31:0] <= write_value;
            else if (csr_write_fire && csr_addr == CSR_MINSTRETH)
                minstret_q[63:32] <= write_value;
            else if (retire_valid && !inhibit_ir)
                minstret_q <= minstret_q + 64'd1;
        end
    end
endmodule
