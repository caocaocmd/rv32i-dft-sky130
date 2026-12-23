`timescale 1ns/1ps
// Harvard ROM (two independent read ports), private RAM, uncached GPIO, UART and Timer.
// Both ports: at most one outstanding response, never same-cycle response.
// RAM is NOT reset; firmware must initialize words before reading.
module rv32i_soc_bus_irq #(
    parameter ROM_HEX = "firmware/stage5_o2_firmware.hex",
    parameter integer UART_CLKS_PER_BIT=825
)(
    input wire clk, rst_n,
    input wire i_req_valid, output wire i_req_ready,
    input wire [31:0] i_req_addr,
    output wire i_rsp_valid, input wire i_rsp_ready,
    output reg [31:0] i_rsp_data, output reg i_rsp_err,
    input wire d_req_valid, output wire d_req_ready,
    input wire [31:0] d_req_addr, input wire d_req_write,
    input wire [31:0] d_req_wdata, input wire [3:0] d_req_wstrb,
    output wire d_rsp_valid, input wire d_rsp_ready,
    output reg [31:0] d_rsp_rdata, output reg d_rsp_err,
    input wire [31:0] gpio_in,
    output reg [31:0] gpio_out,
    input wire uart_rx, output wire uart_tx,
    output wire irq_timer, irq_external
);
    reg [31:0] rom [0:2047];
    reg [31:0] ram [0:1023];
    initial $readmemh(ROM_HEX, rom);
    reg i_pending, d_pending;
    assign i_req_ready = rst_n && !i_pending;
    assign d_req_ready = rst_n && !d_pending;
    assign i_rsp_valid = rst_n && i_pending;
    assign d_rsp_valid = rst_n && d_pending;
    wire ia = i_req_valid && i_req_ready;
    wire da = d_req_valid && d_req_ready;
    wire irom = i_req_addr[31:13] == 0 && i_req_addr[1:0] == 0;
    wire drom = d_req_addr[31:13] == 0 && d_req_addr[1:0] == 0;
    wire dram = d_req_addr[31:12] == 20'h10000 && d_req_addr[1:0] == 0;
    wire dout = d_req_addr == 32'h40000000;
    wire din  = d_req_addr == 32'h40000004;
    // UART registers are MMIO, outside the D-cacheable RAM range.
    wire tx_sel=d_req_addr==32'h40000010;
    wire rx_sel=d_req_addr==32'h40000014;
    wire status_sel=d_req_addr==32'h40000018;
    wire tx_ready,rx_valid,overrun,framing;
    wire [7:0] rx_data;
    wire tx_push=da && tx_sel && d_req_write && d_req_wstrb[0] && tx_ready;
    wire rx_pop=da && rx_sel && !d_req_write && rx_valid;
    wire clear_overrun=da && status_sel && d_req_write && d_req_wstrb[0] && d_req_wdata[2];
    wire clear_framing=da && status_sel && d_req_write && d_req_wstrb[0] && d_req_wdata[3];
    rv32i_uart #(.CLKS_PER_BIT(UART_CLKS_PER_BIT)) u_uart (
        .clk(clk),.rst_n(rst_n),.rx(uart_rx),.tx(uart_tx),
        .tx_push(tx_push),.tx_data(d_req_wdata[7:0]),.tx_ready(tx_ready),
        .rx_pop(rx_pop),.rx_data(rx_data),.rx_valid(rx_valid),
        .clear_overrun(clear_overrun),.clear_framing(clear_framing),
        .overrun(overrun),.framing(framing)
    );
    // Timer is a local, uncached, word-addressed device. A read returns
    // the counter value immediately BEFORE the request acceptance edge.
    wire time_lo_sel=d_req_addr==32'h40000020;
    wire time_hi_sel=d_req_addr==32'h40000024;
    wire cmp_lo_sel=d_req_addr==32'h40000028;
    wire cmp_hi_sel=d_req_addr==32'h4000002c;
    wire [63:0] mtime,mtimecmp;
    wire timer_write=da && d_req_write;
    rv32i_machine_timer u_timer (
        .clk(clk),.rst_n(rst_n),
        .write_time_lo(timer_write && time_lo_sel),
        .write_time_hi(timer_write && time_hi_sel),
        .write_cmp_lo(timer_write && cmp_lo_sel),
        .write_cmp_hi(timer_write && cmp_hi_sel),
        .wdata(d_req_wdata),.wstrb(d_req_wstrb),
        .mtime(mtime),.mtimecmp(mtimecmp),.irq_timer(irq_timer)
    );
    // Local level-sensitive interrupt concentrator (not a PLIC).
    wire irq_raw_sel=d_req_addr==32'h40000030;
    wire irq_enable_sel=d_req_addr==32'h40000034;
    wire irq_active_sel=d_req_addr==32'h40000038;
    wire [2:0] irq_raw={overrun | framing,tx_ready,rx_valid};
    wire [2:0] irq_enable,irq_active;
    rv32i_irq_controller u_irq (
        .clk(clk),.rst_n(rst_n),.sources(irq_raw),
        .enable_write(da && irq_enable_sel && d_req_write && d_req_wstrb[0]),
        .enable_data(d_req_wdata[2:0]),.enable_mask(irq_enable),
        .active(irq_active),.irq_external(irq_external)
    );
    // Registered synchronous data RAM. Writes happen on request acceptance,
    // exactly once. A reset can cancel the response but cannot undo a RAM write.
    integer k;
    always @(posedge clk) begin
        if (da && dram && d_req_write)
            for (k=0;k<4;k=k+1)
                if (d_req_wstrb[k])
                    ram[d_req_addr[11:2]][8*k+:8] <= d_req_wdata[8*k+:8];
    end
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            i_pending <= 0; d_pending <= 0;
            i_rsp_data <= 0; i_rsp_err <= 0;
            d_rsp_rdata <= 0; d_rsp_err <= 0; gpio_out <= 0;
        end else begin
            if (i_pending && i_rsp_ready) i_pending <= 0;
            if (ia) begin
                i_pending <= 1;
                i_rsp_err <= !irom;
                i_rsp_data <= irom ? rom[i_req_addr[12:2]] : 32'd0;
            end
            if (d_pending && d_rsp_ready) d_pending <= 0;
            if (da) begin
                d_pending <= 1;
                d_rsp_rdata <= 0; d_rsp_err <= 0;
                if (dram) begin
                    if (!d_req_write) d_rsp_rdata <= ram[d_req_addr[11:2]];
                end else if (drom && !d_req_write) begin
                    d_rsp_rdata <= rom[d_req_addr[12:2]];
                end else if (dout) begin
                    if (d_req_write) begin
                        if (d_req_wstrb[0]) gpio_out[7:0] <= d_req_wdata[7:0];
                        if (d_req_wstrb[1]) gpio_out[15:8] <= d_req_wdata[15:8];
                        if (d_req_wstrb[2]) gpio_out[23:16] <= d_req_wdata[23:16];
                        if (d_req_wstrb[3]) gpio_out[31:24] <= d_req_wdata[31:24];
                    end else d_rsp_rdata <= gpio_out;
                end else if (din && !d_req_write) begin
                    d_rsp_rdata <= gpio_in;
                end else if (tx_sel && d_req_write) begin
                    // Byte lane zero starts transmission; busy write is an access error.
                    if (d_req_wstrb[0] && !tx_ready) d_rsp_err <= 1;
                end else if (rx_sel && !d_req_write) begin
                    d_rsp_rdata <= rx_valid ? {24'b0,rx_data} : 32'd0;
                end else if (status_sel) begin
                    // Writes clear sticky errors using write-one-to-clear bits 2/3.
                    if (!d_req_write) d_rsp_rdata <= {28'b0,framing,overrun,rx_valid,tx_ready};
                end else if (time_lo_sel || time_hi_sel || cmp_lo_sel || cmp_hi_sel) begin
                    if (!d_req_write) begin
                        if (time_lo_sel) d_rsp_rdata <= mtime[31:0];
                        else if (time_hi_sel) d_rsp_rdata <= mtime[63:32];
                        else if (cmp_lo_sel) d_rsp_rdata <= mtimecmp[31:0];
                        else d_rsp_rdata <= mtimecmp[63:32];
                    end
                end else if (irq_enable_sel) begin
                    if (!d_req_write) d_rsp_rdata <= {29'b0,irq_enable};
                end else if ((irq_raw_sel || irq_active_sel) && !d_req_write) begin
                    d_rsp_rdata <= {29'b0,irq_raw_sel ? irq_raw : irq_active};
                end else begin
                    d_rsp_err <= 1;
                end
            end
        end
    end
endmodule
