`timescale 1ns/1ps
// SCANCTRL7C: TAP/TDR controls five mapped live test-control FFs.
// Five mapped live control FFs drive the existing 54,654-bit behavioral Capture CUT.
module tb_scanctrl8b_memory_tap_capture;
  reg clk=0, rst_n=0, tms=1, tdi=0;
  reg test_strap=0, maintenance_strap=1, func_rst_n=0;
  reg run_sys=1;
  reg tck=0;
  integer half_tck=3;
  reg [31:0] wpi=0;
  reg parallel_clock_enable=0;
  reg [379:0] seq_snapshot={380{1'b1}};
  reg [31:0] sram_dout=0;

  // === SCANCTRL11: Minimal 1024x32 Behavioral SRAM Model ===
  reg live_sram_mode = 1'b0;
  reg [31:0] sram_mem [0:1023];
  reg [31:0] sram_model_dout = 32'h0;
  wire [31:0] sram_dout_mux = live_sram_mode ? sram_model_dout : sram_dout;
  wire [1:0] u_t_state  = {dut.u_memory_partition.n_57734, dut.u_memory_partition.n_57736};
  wire [2:0] u_t_phase  = {dut.u_memory_partition.n_63609, dut.u_memory_partition.n_37590, dut.u_memory_partition.n_37586};
  wire       u_t_second = dut.u_memory_partition.n_63651;
  wire [9:0] u_p_addr   = {dut.u_memory_partition.n_63660, dut.u_memory_partition.n_74050,
                           dut.u_memory_partition.n_74040, dut.u_memory_partition.n_74011,
                           dut.u_memory_partition.n_74020, dut.u_memory_partition.n_74018,
                           dut.u_memory_partition.n_74028, dut.u_memory_partition.n_74044,
                           dut.u_memory_partition.n_74003, dut.u_memory_partition.n_74032};
  reg [7:0] u_instr;
  always @* case (u_t_phase)
    3'd0: u_instr = 8'h04;
    3'd1: u_instr = 8'h62;
    3'd2: u_instr = 8'h2a;
    3'd3: u_instr = 8'h63;
    3'd4: u_instr = 8'h2b;
    3'd5: u_instr = 8'h00;
    default: u_instr = 8'h00;
  endcase
  wire        u_opwrite = u_t_second ? u_instr[5] : u_instr[2];
  wire        u_bg_bit  = u_t_second ? u_instr[6] : u_instr[3];
  wire [31:0] u_wdata   = u_bg_bit ? 32'hFFFF_FFFF : 32'h0000_0000;
  integer sm_i, live_wait_cycles;
  initial for (sm_i = 0; sm_i < 1024; sm_i = sm_i + 1) sram_mem[sm_i] = 32'h0;
  always @(posedge clk) begin
    if (live_sram_mode && mem_rst_n && u_t_state == 2'd1) begin
      if (u_opwrite) sram_mem[u_p_addr] <= u_wdata;
      else           sram_model_dout    <= sram_mem[u_p_addr];
    end
  end

  // Preserve actual Memory snapshot initialization; reset semantics were verified in 8A.
  reg mem_rst_n=1'b1;
  reg synthetic_ready_override=1'b0;

  wire tdo, tdo_oe;
  wire [3:0] tap_state, active_ir;
  wire [2:0] sib_open, wrapper_ir;
  wire [23:0] instrument_control;
  wire [7:0] scan_status;
  wire cpu_clk, cpu_rst_n, test_active, test_ready, maintenance_ready;
  wire live_maint_mode, live_maint_mode_d;
  wire live_release_q, live_mode_sampled, live_strap_q, live_gate_open;
  wire ref_match;
  wire [379:0] live_snapshot_observe;
  wire reset_release, shift_mode, step;
  wire [31:0] wpo;
  wire parallel_active;
  wire capture_cpu_clk, capture_cpu_reset_n;
  wire [54653:0] scan_q_observe, scan_d_observe, scan_de_observe;
  wire [54653:0] scan_de_mask_observe, capture_next_observe;
  wire [3415:0] sce_leaf_observe;
  wire memory_state8_q, memory_state1_q;
  wire [333:0] memory_q_observe, memory_d_observe, memory_de_observe;
  wire [333:0] memory_q_ref;
  wire [379:0] effective_snapshot_observe;
  integer memory_system_clock_pulses=0, memory_seq_compare_cycles=0;

  integer cpu_pulses=0, controller_pulses=0, parallel_clock_pulses=0;
  integer capture_cut_clock_pulses=0;
  integer serial_reads=0, commands=0, functional_capture_steps=0;
  integer captured_bits_total=0, unloaded_bits_total=0;
  integer before_cpu, before_controller, before_cut_clock;
  integer i,j,c,t,len,start_idx,polls,idx;
  integer d_ones,d_zeros,de_ones,de_zeros,d_diff,de_diff,checked;
  reg [7:0] st;
  reg [176:0] rx;
  reg [31:0] expected_wpo;
  reg [54653:0] oracle_words [0:7];
  reg [411:0] snapshot_words [0:1];
  reg [411:0] actual_snapshot_words [0:1];
  reg [54653:0] expected_q, previous_d, previous_de;
  integer chain_len[0:31];
  integer chain_off[0:31];

  scanctrl8b_memory_tap_capture_integration dut (
    .clk(clk), .tck(tck), .rst_n(rst_n), .tms(tms), .tdi(tdi),
    .test_strap(test_strap), .maintenance_strap(maintenance_strap), .func_rst_n(func_rst_n),
    .parallel_clock_enable(parallel_clock_enable),
    .wpi(wpi), .seq_snapshot(seq_snapshot), .sram_dout(sram_dout_mux),
    .mem_rst_n(mem_rst_n), .synthetic_ready_override(synthetic_ready_override),
    .memory_state8_q(memory_state8_q), .memory_state1_q(memory_state1_q),
    .memory_q_observe(memory_q_observe), .memory_d_observe(memory_d_observe),
    .memory_de_observe(memory_de_observe),
    .effective_snapshot_observe(effective_snapshot_observe),
    .tdo(tdo), .tdo_oe(tdo_oe), .tap_state(tap_state),
    .active_ir(active_ir), .sib_open(sib_open), .wrapper_ir(wrapper_ir),
    .instrument_control(instrument_control), .scan_status(scan_status),
    .wpo(wpo), .parallel_active(parallel_active),
    .cpu_clk(cpu_clk), .cpu_rst_n(cpu_rst_n),
    .test_active(test_active), .test_ready(test_ready),
    .reset_release(reset_release), .shift_mode(shift_mode), .step(step),
    .maintenance_ready(maintenance_ready),
    .maint_mode(live_maint_mode), .maint_mode_d(live_maint_mode_d),
    .release_q(live_release_q), .mode_sampled(live_mode_sampled),
    .strap_q(live_strap_q), .gate_open(live_gate_open), .ref_match(ref_match),
    .live_snapshot_observe(live_snapshot_observe),
    .capture_cpu_clk(capture_cpu_clk),
    .capture_cpu_reset_n(capture_cpu_reset_n),
    .scan_q_observe(scan_q_observe), .scan_d_observe(scan_d_observe),
    .scan_de_observe(scan_de_observe),
    .scan_de_mask_observe(scan_de_mask_observe),
    .capture_next_observe(capture_next_observe),
    .sce_leaf_observe(sce_leaf_observe)
  );

  scanctrl8b_memory_seq_oracle u_memory_seq_oracle (
    .clk(clk), .rst_n(mem_rst_n), .d(memory_d_observe),
    .de(memory_de_observe), .q(memory_q_ref)
  );

  always @(posedge clk) begin
    memory_system_clock_pulses=memory_system_clock_pulses+1;
    #1;
    if (memory_q_observe !== memory_q_ref)
      $fatal(1,"SCANCTRL8B 334-FF sequential Liberty reference mismatch");
    if (memory_state8_q !== memory_q_observe[36] ||
        memory_state1_q !== memory_q_observe[45])
      $fatal(1,"SCANCTRL8B state8/state1 output alias mismatch");
    memory_seq_compare_cycles=memory_seq_compare_cycles+1;
  end

  always #5 begin
    if (run_sys) clk=~clk;
    else clk=0;
  end

  always @(posedge clk or negedge clk) begin
    #1;
    if (rst_n) begin
      if (!ref_match)
        $fatal(1,"SCANCTRL7C mapped five-FF state diverged from RTL reference");
      if (cpu_clk !== capture_cpu_clk)
        $fatal(1,"SCANCTRL7C CPU clock and Capture CUT clock diverged");
      if (cpu_rst_n !== capture_cpu_reset_n)
        $fatal(1,"SCANCTRL7C CPU reset and Capture CUT reset diverged");
    end
  end

  always @(posedge cpu_clk)
    if (cpu_rst_n && test_active && maintenance_ready && test_ready) begin
      cpu_pulses=cpu_pulses+1;
      if (parallel_clock_enable && parallel_active)
        parallel_clock_pulses=parallel_clock_pulses+1;
    end

  always @(posedge step)
    controller_pulses=controller_pulses+1;

  always @(posedge capture_cpu_clk)
    if (capture_cpu_reset_n)
      capture_cut_clock_pulses=capture_cut_clock_pulses+1;

  task tick(input bit t, input bit d);
    begin
      tms=t;
      tdi=d;
      #(half_tck); tck=1;
      #(half_tck); tck=0;
      #(half_tck);
    end
  endtask

  task idle(input integer n);
    integer a;
    begin
      for(a=0;a<n;a=a+1) tick(0,0);
    end
  endtask

  task ir(input [3:0] op);
    integer a;
    reg [3:0] ir_capture;
    begin
      if (tap_state !== 4'd1)
        $fatal(1,"IR task not in Run-Test/Idle state=%0d",tap_state);
      tick(1,0); tick(1,0); tick(0,0); tick(0,0);
      for(a=0;a<4;a=a+1) begin
        if (tdo_oe !== 1'b1 || tap_state !== 4'd11)
          $fatal(1,"IR shift state/enable mismatch");
        ir_capture[a]=tdo;
        tick(a==3,op[a]);
      end
      tick(1,0);
      tick(0,0);
      if (ir_capture !== 4'b0001 || active_ir !== op)
        $fatal(1,"IR capture/update mismatch got=%b active=%h expected=%h",
               ir_capture,active_ir,op);
    end
  endtask

  task dr(input integer n, input [176:0] tx, output reg [176:0] rdata);
    integer a;
    begin
      tick(1,0); tick(0,0); tick(0,0);
      rdata=177'b0;
      for(a=0;a<n;a=a+1) begin
        if (tdo_oe !== 1'b1 || tap_state !== 4'd4)
          $fatal(1,"DR shift state/enable mismatch state=%0d",tap_state);
        rdata[a]=tdo;
        tick(a==n-1,tx[a]);
      end
      tick(1,0);
      tick(0,0);
    end
  endtask

  task wir(input [2:0] op);
    reg [176:0] rdata;
    begin
      ir(4'h4);
      dr(3,{174'b0,op},rdata);
      if (wrapper_ir !== op || rdata[2:0] !== 3'b001)
        $fatal(1,"WIR update/readback mismatch got=%b rx=%b",wrapper_ir,rdata[2:0]);
    end
  endtask

  task open_scan;
    reg [176:0] rdata;
    begin
      ir(4'h3);
      dr(3,177'd7,rdata);
      if (sib_open !== 3'b111)
        $fatal(1,"failed to open all SIBs: %b",sib_open);
      dr(51,(177'd1<<34),rdata);
      if (rdata[16:9] !== 8'h40 || rdata[33:26] !== 8'h50 ||
          sib_open !== 3'b100 || instrument_control !== 24'h000000)
        $fatal(1,"failed to isolate SIB2: SIB=%b control=%h",sib_open,instrument_control);
    end
  endtask

  task write_cmd(input [7:0] cbyte);
    reg [176:0] rdata;
    begin
      if (active_ir !== 4'h3 || sib_open !== 3'b100)
        $fatal(1,"TDR route not selected before command write");
      dr(19,(({169'b0,cbyte})<<3)|177'd4,rdata);
      if (instrument_control !== {cbyte,16'b0})
        $fatal(1,"TDR Update-DR mismatch expected=%h actual=%h",
               cbyte,instrument_control);
      if (sib_open !== 3'b100)
        $fatal(1,"SIB2 route changed after command write: %b",sib_open);
    end
  endtask

  task read_status(output reg [7:0] status_byte);
    reg [176:0] rdata;
    begin
      dr(19,(({169'b0,instrument_control[23:16]})<<3)|177'd4,rdata);
      if (rdata[2:0] !== 3'b100)
        $fatal(1,"TDO SIB route bits wrong: %b",rdata[2:0]);
      if (sib_open !== 3'b100)
        $fatal(1,"SIB2 route lost during status read");
      status_byte=rdata[18:11];
      serial_reads=serial_reads+1;
    end
  endtask

  task command(input [3:0] opcode, input bit expect_error);
    reg [7:0] status_byte;
    integer local_polls;
    begin
      write_cmd(8'h00);
      write_cmd({3'b000,opcode,1'b1});
      commands=commands+1;
      status_byte=8'h80;
      local_polls=0;
      while(status_byte[7] || !status_byte[6]) begin
        read_status(status_byte);
        local_polls=local_polls+1;
        if(local_polls>20)
          $fatal(1,"TDO status timeout opcode=%0d status=%h",opcode,status_byte);
      end
      if(status_byte !== (expect_error ? 8'h60 : 8'h40))
        $fatal(1,"TDO command status opcode=%0d status=%h",opcode,status_byte);
    end
  endtask

  task check_access(input bit expected_active);
    begin
      if (parallel_active !== expected_active)
        $fatal(1,"parallel_active mismatch expected=%b actual=%b",
               expected_active,parallel_active);
      if (sce_leaf_observe !== {3416{expected_active}})
        $fatal(1,"SCE leaf tree mismatch expected=%b",expected_active);
      if (!expected_active && wpo !== 32'b0)
        $fatal(1,"WPO adapter did not close when parallel access disabled: %h",wpo);
    end
  endtask

  task do_step;
    begin
      before_controller=controller_pulses;
      before_cpu=cpu_pulses;
      before_cut_clock=capture_cut_clock_pulses;
      command(4'd4,1'b0);
      if(controller_pulses !== before_controller+1)
        $fatal(1,"controller step pulse mismatch before=%0d after=%0d",
               before_controller,controller_pulses);
      if(cpu_pulses !== before_cpu+1)
        $fatal(1,"gated CPU clock pulse mismatch before=%0d after=%0d",
               before_cpu,cpu_pulses);
      if(capture_cut_clock_pulses !== before_cut_clock+1)
        $fatal(1,"live gate pulse did not reach Capture CUT clock before=%0d after=%0d",
               before_cut_clock,capture_cut_clock_pulses);
      if (cpu_clk !== capture_cpu_clk || !ref_match)
        $fatal(1,"live CPU/CUT clock or five-FF reference mismatch during step");
      if (sce_leaf_observe !== {3416{parallel_active}})
        $fatal(1,"SCE tree lost consistency during CPU step");
    end
  endtask

  task maintenance_low_sample_hold_smoke;
    begin
      @(negedge clk); #1;
      rst_n=0;
      test_strap=1;
      maintenance_strap=0;
      func_rst_n=0;
      repeat(4) tick(1,0);
      rst_n=1;
      repeat(4) tick(1,0);
      tick(0,0);
      idle(8);
      if (live_maint_mode !== 1'b0 || live_mode_sampled !== 1'b1 ||
          live_snapshot_observe[5] !== 1'b0 || live_maint_mode_d !== 1'b0)
        $fatal(1,"live maint_mode did not sample low maintenance_strap");
      maintenance_strap=1;
      repeat(4) @(posedge clk);
      #1;
      if (live_maint_mode !== 1'b0 || live_snapshot_observe[5] !== 1'b0 || live_maint_mode_d !== 1'b0)
        $fatal(1,"live maint_mode failed to hold sampled-low strap");
      $display("LIVE MAINTENANCE STRAP LOW SAMPLE/HOLD PASS");
    end
  endtask

  task reset_env;
    begin
      @(negedge clk); #1;
      rst_n=0;
      test_strap=1;
      maintenance_strap=1;
      func_rst_n=0;
      repeat(4) tick(1,0);
      rst_n=1;
      repeat(4) tick(1,0);
      tick(0,0);
      idle(8);
      if (test_active !== 1'b1 || maintenance_ready !== 1'b1 || test_ready !== 1'b0)
        $fatal(1,"synthetic ready snapshot did not activate the live CPU test controller");
      if (!ref_match || live_maint_mode !== 1'b1 || live_snapshot_observe[5] !== 1'b1 ||
            live_mode_sampled !== 1'b1 || live_strap_q !== 1'b1)
        $fatal(1,"live mode/strap sampling did not match the RTL reference");
    end
  endtask

  task reset_env_actual;
    begin
      @(negedge clk); #1;
      rst_n=0;
      test_strap=1;
      maintenance_strap=1;
      func_rst_n=0;
      repeat(4) tick(1,0);
      rst_n=1;
      repeat(4) tick(1,0);
      tick(0,0);
      idle(8);
      if (live_maint_mode !== 1'b1 || live_snapshot_observe[5] !== 1'b1 ||
          test_active !== 1'b1 || maintenance_ready !== 1'b0 || test_ready !== 1'b0 ||
          live_release_q !== 1'b0 || live_gate_open !== 1'b1 || !ref_match)
        $fatal(1,"actual SCANCTRL5B memory-state snapshot did not deny test release with live maint_mode");
      if (synthetic_ready_override !== 1'b0 ||
          live_snapshot_observe[4] !== memory_state8_q ||
          live_snapshot_observe[6] !== memory_state1_q)
        $fatal(1,"actual memory state8/state1 outputs were not bound into TAP control snapshot");
    end
  endtask

  task set_snapshot(input integer seed);
    begin
      if (seed<1 || seed>2) $fatal(1,"invalid snapshot seed=%0d",seed);
      seq_snapshot=snapshot_words[seed-1][379:0];
      if (live_sram_mode) seq_snapshot[36]=1'b0; // keep read_spare=0
      sram_dout=snapshot_words[seed-1][411:380];
      #2;
      if (seq_snapshot[3] !== 1'b1 || seq_snapshot[4] !== 1'b1 ||
          seq_snapshot[5] !== 1'b1 || seq_snapshot[6] !== 1'b0)
        $fatal(1,"synthetic snapshot seed=%0d does not satisfy frozen maintenance-ready cutpoints",seed);
      if (live_release_q !== 1'b1 || live_mode_sampled !== 1'b1 ||
          live_strap_q !== 1'b1 || live_gate_open !== 1'b0)
        $fatal(1,"live CPU test-control state is not at the expected idle/ready point seed=%0d",seed);
      if (live_maint_mode !== 1'b1 || live_snapshot_observe[5] !== live_maint_mode)
         $fatal(1,"live maint_mode snapshot overlay mismatch seed=%0d",seed);
      if (synthetic_ready_override !== 1'b0 ||
          memory_state8_q !== 1'b1 || memory_state1_q !== 1'b0 ||
          effective_snapshot_observe[4] !== 1'b1 ||
          effective_snapshot_observe[6] !== 1'b0)
        $fatal(1,"live SRAM ready state did not drive state8=1/state1=0 seed=%0d",seed);
       if (live_snapshot_observe[30] !== live_release_q ||
          live_snapshot_observe[132] !== live_mode_sampled ||
          live_snapshot_observe[221] !== live_strap_q ||
          live_snapshot_observe[379] !== live_gate_open)
        $fatal(1,"five-live-FF snapshot overlay mismatch seed=%0d",seed);
      if (capture_cpu_clk !== cpu_clk || !ref_match)
        $fatal(1,"capture clock/live-state reference mismatch seed=%0d",seed);
      if (capture_cpu_reset_n !== cpu_rst_n)
        $fatal(1,"capture reset binding mismatch for snapshot seed=%0d",seed);
    end
  endtask

  task load_chains(input integer seed);
    integer before_cpu_local, before_parallel_local;
    begin
      check_access(1'b1);
      if (parallel_clock_enable !== 1'b0)
        $fatal(1,"parallel clock enable was already active before WPI load");
      before_cpu_local=cpu_pulses;
      before_parallel_local=parallel_clock_pulses;

      // Arm the parallel clock gate from a stable clk phase. The next negedge
      // opens the real cpu_test_control gate; WPI is then changed at each
      // negedge and sampled by the following gated CPU rising edge.
      @(posedge clk); #1;
      parallel_clock_enable=1'b1;
      for(t=0;t<1708;t=t+1) begin
        @(negedge clk); #1;
        wpi=32'b0;
        for(c=0;c<32;c=c+1) begin
          if (t<1708-chain_len[c]) wpi[c]=1'b0;
          else wpi[c]=oracle_words[(seed-1)*4][chain_off[c]+1707-t];
        end
        if (parallel_active !== 1'b1 ||
            sce_leaf_observe !== {3416{1'b1}})
          $fatal(1,"parallel access/SCE tree lost during WPI cycle=%0d",t);
        @(posedge cpu_clk); #1;
        if ((t%256)==255)
          $display("WPI SHIFT PROGRESS seed=%0d cycles=%0d/1708",seed,t+1);
      end
      parallel_clock_enable=1'b0;
      @(negedge clk); #1;
      if (cpu_clk !== 1'b0)
        $fatal(1,"CPU clock gate did not close after WPI burst");
      @(posedge clk); #1;
      if (cpu_clk !== 1'b0)
        $fatal(1,"CPU clock gate passed an extra WPI clock after burst");
      if (cpu_pulses !== before_cpu_local+1708 ||
          parallel_clock_pulses !== before_parallel_local+1708)
        $fatal(1,"WPI parallel clock count mismatch cpu=%0d parallel=%0d",
               cpu_pulses-before_cpu_local,
               parallel_clock_pulses-before_parallel_local);
      if (scan_q_observe !== oracle_words[(seed-1)*4])
        $fatal(1,"WPI load/order mismatch seed=%0d",seed);
      $display("TAP CONTROLLED WPI LOAD PASS seed=%0d cycles=1708",seed);
    end
  endtask

  task capture_and_unload(input integer seed);
    integer before_cpu_local, before_parallel_local;
    begin
      command(4'd3,1'b0);
      check_access(1'b0);
      if (shift_mode !== 1'b0 || wpo !== 32'b0)
        $fatal(1,"Capture mode did not close shift adapter");
      before_cpu_local=cpu_pulses;
      parallel_clock_enable=1'b1;
      repeat(2) begin
        @(posedge clk); #1;
        if (cpu_clk !== 1'b0)
          $fatal(1,"Capture mode allowed parallel shift clock");
      end
      parallel_clock_enable=1'b0;
      if (cpu_pulses !== before_cpu_local)
        $fatal(1,"Capture mode generated an unintended parallel CPU pulse");

      if (scan_q_observe !== oracle_words[(seed-1)*4])
        $fatal(1,"pre-capture Q oracle mismatch seed=%0d",seed);
      if (scan_d_observe !== oracle_words[(seed-1)*4+1])
        $fatal(1,"D-cone oracle mismatch seed=%0d",seed);
      if (scan_de_observe !== oracle_words[(seed-1)*4+2])
        $fatal(1,"DE-cone oracle mismatch seed=%0d",seed);
      if (capture_next_observe !== oracle_words[(seed-1)*4+3])
        $fatal(1,"capture next-state oracle mismatch seed=%0d",seed);

      d_ones=0; d_zeros=0; de_ones=0; de_zeros=0;
      for(i=0;i<54654;i=i+1) begin
        if(scan_d_observe[i]) d_ones=d_ones+1; else d_zeros=d_zeros+1;
        if(scan_de_mask_observe[i]) begin
          if(scan_de_observe[i]) de_ones=de_ones+1;
          else de_zeros=de_zeros+1;
        end
      end
      if(d_ones==0 || d_zeros==0)
        $fatal(1,"D vector lacks binary diversity seed=%0d",seed);
      if(de_ones==0 || de_zeros==0)
        $fatal(1,"DE vector lacks enabled/held diversity seed=%0d ones=%0d zeros=%0d",
               seed,de_ones,de_zeros);

      expected_q=capture_next_observe;
      do_step();
      functional_capture_steps=functional_capture_steps+1;
      captured_bits_total=captured_bits_total+54654;
      if(scan_q_observe !== expected_q)
        $fatal(1,"functional Capture state mismatch seed=%0d",seed);
      $display("FUNCTIONAL CAPTURE PASS seed=%0d D1=%0d D0=%0d DE1=%0d DE0=%0d",
               seed,d_ones,d_zeros,de_ones,de_zeros);

      command(4'd2,1'b0);
      check_access(1'b1);
      wpi=32'b0;
      checked=0;
      before_cpu_local=cpu_pulses;
      before_parallel_local=parallel_clock_pulses;
      @(posedge clk); #1;
      parallel_clock_enable=1'b1;
      for(t=0;t<1708;t=t+1) begin
        @(negedge clk); #1;
        expected_wpo=32'b0;
        for(c=0;c<32;c=c+1) begin
          if(t<chain_len[c]) begin
            idx=chain_off[c]+chain_len[c]-1-t;
            expected_wpo[c]=expected_q[idx];
            checked=checked+1;
          end
        end
        if(wpo !== expected_wpo)
          $fatal(1,"WPO unload mismatch seed=%0d cycle=%0d expected=%08x actual=%08x",
                 seed,t,expected_wpo,wpo);
        if (parallel_active !== 1'b1 ||
            sce_leaf_observe !== {3416{1'b1}})
          $fatal(1,"parallel access/SCE tree lost during WPO cycle=%0d",t);
        wpi=32'b0;
        @(posedge cpu_clk); #1;
        if ((t%256)==255)
          $display("WPO SHIFT PROGRESS seed=%0d cycles=%0d/1708",seed,t+1);
      end
      parallel_clock_enable=1'b0;
      @(negedge clk); #1;
      if (cpu_clk !== 1'b0)
        $fatal(1,"CPU clock gate did not close after WPO burst");
      @(posedge clk); #1;
      if (cpu_clk !== 1'b0)
        $fatal(1,"CPU clock gate passed an extra WPO clock after burst");
      if (cpu_pulses !== before_cpu_local+1708 ||
          parallel_clock_pulses !== before_parallel_local+1708)
        $fatal(1,"WPO parallel clock count mismatch cpu=%0d parallel=%0d",
               cpu_pulses-before_cpu_local,
               parallel_clock_pulses-before_parallel_local);
      if(checked!=54654 || wpo!==32'b0)
        $fatal(1,"WPO unload coverage/drain mismatch seed=%0d checked=%0d wpo=%h",
               seed,checked,wpo);
      unloaded_bits_total=unloaded_bits_total+checked;
      $display("TAP CONTROLLED WPO UNLOAD PASS seed=%0d bits=%0d",seed,checked);
    end
  endtask

  initial begin
    $readmemh("oracle.hex",oracle_words);
    $readmemh("snapshot.hex",snapshot_words);
    $readmemh("actual_snapshot.hex",actual_snapshot_words);

    seq_snapshot=actual_snapshot_words[0][379:0];
    sram_dout=actual_snapshot_words[0][411:380];
    synthetic_ready_override=1'b0;
    mem_rst_n=1'b1;
    #1;
    if (memory_state8_q !== 1'b0 || memory_state1_q !== 1'b1)
      $fatal(1,"SCANCTRL8B memory model did not load actual snapshot state8=0/state1=1");
    if (effective_snapshot_observe[4] !== memory_state8_q ||
        effective_snapshot_observe[6] !== memory_state1_q)
      $fatal(1,"SCANCTRL8B live memory-state snapshot binding failed");
    if (memory_q_observe !== memory_q_ref)
      $fatal(1,"SCANCTRL8B initial 334-FF sequential reference mismatch");
    $display("SCANCTRL8B MEMORY SNAPSHOT INITIALIZATION/BIND PASS state8=%b state1=%b",
             memory_state8_q,memory_state1_q);

    for(i=0;i<30;i=i+1) begin chain_len[i]=1708; chain_off[i]=i*1708; end
    chain_len[30]=1707; chain_off[30]=51240;
    chain_len[31]=1707; chain_off[31]=52947;

    // First exercise low-strapped live maint_mode sampling/hold before TAP setup.
    maintenance_low_sample_hold_smoke();

    // First preserve the actual SCANCTRL5B frozen memory state: state8=0,
    // maint_mode=1, state1=1. The mapped live controller must deny release.
    seq_snapshot=actual_snapshot_words[0][379:0];
    sram_dout=actual_snapshot_words[0][411:380];
    reset_env_actual();
    maintenance_strap=1'b0;
    repeat(4) @(posedge clk);
    #1;
    if (live_maint_mode !== 1'b1 || live_snapshot_observe[5] !== 1'b1 || live_maint_mode_d !== 1'b1)
      $fatal(1,"live maint_mode failed to hold sampled-high strap");
    $display("LIVE MAINTENANCE STRAP HIGH SAMPLE/HOLD PASS");
    maintenance_strap=1'b1;
    wir(3'b001);
    open_scan();
    command(4'd1,1'b1);
    if (maintenance_ready !== 1'b0 || test_ready !== 1'b0 ||
        reset_release !== 1'b0 || live_release_q !== 1'b0 || live_gate_open !== 1'b1)
      $fatal(1,"actual memory-state snapshot unexpectedly allowed TAP test release");
    check_access(1'b0);
    $display("SCANCTRL8B MEMORY-DRIVEN TAP DENIAL PASS state8=%b maint_mode=1 state1=%b",
             memory_state8_q,memory_state1_q);
    $display("ACTUAL MEMORY SNAPSHOT TAP DENIAL PASS state8=%b maint_mode=1 state1=%b",
             memory_state8_q,memory_state1_q);

    // Next use explicitly synthetic, maintenance-ready cutpoint values. The
    // scan D/DE oracle is regenerated for these exact frozen inputs.
    // SCANCTRL11: No synthetic override! Run real PMBIST+BIRA with 1024x32 SRAM model.
    synthetic_ready_override=1'b0;
    live_sram_mode=1'b1;
    seq_snapshot=snapshot_words[0][379:0];
    seq_snapshot[36]=1'b0; // force read_spare=0 so main_dout reaches PMBIST
    sram_dout=snapshot_words[0][411:380];
    mem_rst_n=1'b0;
    repeat(4) @(posedge clk);
    @(negedge clk); mem_rst_n=1'b1;
    live_wait_cycles=0;
    while (!(memory_state8_q === 1'b1 && memory_state1_q === 1'b0) && live_wait_cycles < 50000) begin
      @(posedge clk);
      live_wait_cycles = live_wait_cycles + 1;
    end
    if (memory_state8_q !== 1'b1 || memory_state1_q !== 1'b0)
      $fatal(1,"SCANCTRL11 live SRAM PMBIST+BIRA did not reach state8=1/state1=0 (cycles=%0d state8=%b state1=%b)",
             live_wait_cycles, memory_state8_q, memory_state1_q);
    $display("SCANCTRL11 LIVE SRAM PMBIST+BIRA READY PASS cycles=%0d state8=%b state1=%b synthetic_ready_override=%b",
             live_wait_cycles, memory_state8_q, memory_state1_q, synthetic_ready_override);
    reset_env();
    wir(3'b001);
    if(wrapper_ir !== 3'b001)
      $fatal(1,"real WIR did not enter INTEST");
    open_scan();
    $display("REAL TAP WIR/SIB ROUTE PASS");

    command(4'd1,1'b0);
    if (!reset_release || !test_ready || !cpu_rst_n || !ref_match)
      $fatal(1,"TDR reset-release command did not reach mapped live CPU test control");
    command(4'd2,1'b0);
    check_access(1'b1);
    if (!shift_mode)
      $fatal(1,"TDR Shift command did not enable shift mode");
    $display("REAL TAP/TDR/CDC/FIVE-LIVE-FF CONTROL PASS");

    // Unlike SCANCTRL5B, do not force seq_snapshot[379] low as a separate
    // artificial clock cut. The live mapped gate_open FF must drive both clocks.
    if (live_gate_open !== 1'b0 || cpu_clk !== 1'b0 || capture_cpu_clk !== 1'b0)
      $fatal(1,"live gate did not start closed before the first step smoke");
    do_step();
    if (capture_cut_clock_pulses != 1 || cpu_pulses != 1 ||
        cpu_clk !== capture_cpu_clk || !ref_match)
      $fatal(1,"live gate step smoke did not reach the Capture CUT clock exactly once");
    $display("LIVE GATE CPU/CAPTURE CLOCK ALIGNMENT PASS");

    set_snapshot(1);
    load_chains(1);
    capture_and_unload(1);
    previous_d=scan_d_observe;
    previous_de=scan_de_observe;

    set_snapshot(2);
    load_chains(2);
    d_diff=0; de_diff=0;
    for(i=0;i<54654;i=i+1) begin
      if(scan_d_observe[i] !== previous_d[i]) d_diff=d_diff+1;
      if(scan_de_mask_observe[i] && (scan_de_observe[i] !== previous_de[i]))
        de_diff=de_diff+1;
    end
    if(d_diff==0 || de_diff==0)
      $fatal(1,"D/DE cone did not respond to second synthetic snapshot Ddiff=%0d DEdiff=%0d",
             d_diff,de_diff);
    capture_and_unload(2);

    if(functional_capture_steps!=2 || captured_bits_total!=109308 ||
       unloaded_bits_total!=109308)
      $fatal(1,"Capture/unload aggregate count mismatch captures=%0d captured=%0d unloaded=%0d",
             functional_capture_steps,captured_bits_total,unloaded_bits_total);
    // This checkpoint is before the final Stop and post-INTEST denied command.
    // Ten command transactions have completed here; the final two are checked below.
    if(cpu_pulses!=6835 || controller_pulses!=3 ||
       parallel_clock_pulses!=6832 || capture_cut_clock_pulses!=6835 ||
       commands!=10)
      $fatal(1,"pre-cleanup aggregate mismatch cpu=%0d tdr_step=%0d parallel=%0d cut=%0d commands=%0d",
             cpu_pulses,controller_pulses,parallel_clock_pulses,capture_cut_clock_pulses,commands);

    // Stop, leave INTEST, then prove the real guard denies a Shift command.
    command(4'd0,1'b0);
    if(reset_release || shift_mode || test_ready || cpu_rst_n)
      $fatal(1,"TDR Stop command did not revoke CPU test access");
    wir(3'b000);
    idle(8);
    #1;
    if(wrapper_ir!==3'b000 || parallel_active || shift_mode || reset_release ||
       test_ready || wpo!==32'b0 || live_gate_open!==1'b0)
      $fatal(1,"real WIR exit did not close Guard/controller/live clock gate");
    ir(4'h3);
    if (sib_open !== 3'b100)
      $fatal(1,"SIB2 route not retained after WIR exit: %b",sib_open);
    command(4'd2,1'b1);
    check_access(1'b0);
    parallel_clock_enable=1'b1;
    repeat(4) begin
      @(posedge clk); #1;
      if (cpu_clk !== 1'b0 || capture_cpu_clk !== 1'b0 || live_gate_open !== 1'b0)
        $fatal(1,"INTEST Guard allowed live CPU/Capture clock after WIR exit");
    end
    parallel_clock_enable=1'b0;

    if(cpu_pulses!=6835 || controller_pulses!=3 ||
       parallel_clock_pulses!=6832 || capture_cut_clock_pulses!=6835 ||
       commands!=12)
      $fatal(1,"clock pulse aggregate mismatch cpu=%0d tdr_step=%0d parallel=%0d cut=%0d",
             cpu_pulses,controller_pulses,parallel_clock_pulses,capture_cut_clock_pulses);

    if(memory_seq_compare_cycles==0 ||
       memory_system_clock_pulses!=memory_seq_compare_cycles ||
       memory_q_observe!==memory_q_ref)
      $fatal(1,"SCANCTRL8B memory sequential reference coverage mismatch");

    $display("SCANCTRL8B 339-FF MEMORY+TAP-TO-FUNCTIONAL-CAPTURE CUT PASS memory_ff=334 memory_comb=828 cpu_test_live_ff=5 unique_live_ff=339 scan_ff=54654 chains=32 rounds=2 captured_bits=%0d unload_bits=%0d memory_seq_cycles=%0d live_ff=5 d_cone_comb=14 cpu_pulses=%0d controller_pulses=%0d parallel_clock_pulses=%0d cut_clock_pulses=%0d serial_reads=%0d commands=%0d d_diff=%0d de_diff=%0d memory_state8=%b memory_state1=%b synthetic_ready_override=%b",
             captured_bits_total,unloaded_bits_total,memory_seq_compare_cycles,
             cpu_pulses,controller_pulses,parallel_clock_pulses,capture_cut_clock_pulses,
             serial_reads,commands,d_diff,de_diff,memory_state8_q,memory_state1_q,
             synthetic_ready_override);
    $finish;
  end

  initial begin
    #200000000;
    $fatal(1,"SCANCTRL7C LIVE5-FF TAP-TO-FUNCTIONAL-CAPTURE TIMEOUT");
  end
endmodule
