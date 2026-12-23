#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

TS=$(date +%Y%m%d_%H%M%S)
RUN_DIR="runs/$TS"
BUILD_DIR="$RUN_DIR/build"
mkdir -p "$BUILD_DIR"
cp data/*.hex "$BUILD_DIR/" 2>/dev/null || true

verilator --cc --main --exe --timing --threads 1 --verilate-jobs 1 \
  --output-split 10000 --output-split-cfuncs 10000 \
  --Mdir "$BUILD_DIR/obj_dir" \
  --top-module tb_scanctrl8b_memory_tap_capture \
  -Wno-fatal -CFLAGS "-O1" \
  rtl/models_8b_merged.v rtl/cut.v rtl/ijtag_sib.v rtl/ijtag_tdr.v rtl/ijtag_tdr_status_eco.v \
  rtl/ijtag_wrapper_tap_scanctrl3.v rtl/jtag_boundary_cell.v rtl/jtag_tap_fsm.v \
  rtl/rv32i_boundary_wrapper_jtag.v rtl/scanctrl_cdc.v rtl/scanctrl3_serial_demo_parallel_live5.v \
  rtl/scanctrl5a_access_adapter_cut.v rtl/scanctrl6b_four_ff_live.v rtl/scanctrl7b_maint_mode_live.v \
  rtl/scanctrl7b_five_ff_live.v rtl/cpu_test_control_state_ref.v \
  rtl/cpu_test_control_five_ff_state_ref.v rtl/scanctrl7c_snapshot_overlay.v \
  rtl/scanctrl7c_live_capture_integration.v rtl/capture_scalar.v \
  rtl/scanctrl8a_memory_core_closed_cut.v rtl/scanctrl8b_memory_tap_capture_integration.v \
  rtl/scanctrl8b_memory_seq_oracle.v \
  tb/tb_scanctrl8b_memory_tap_capture.sv > "$RUN_DIR/verilate.log" 2>&1

make -C "$BUILD_DIR/obj_dir" -f Vtb_scanctrl8b_memory_tap_capture.mk -j"${JOBS:-2}" \
  OPT_FAST=-O1 OPT_SLOW=-O1 > "$RUN_DIR/build.log" 2>&1

(cd "$BUILD_DIR" && ./obj_dir/Vtb_scanctrl8b_memory_tap_capture) | tee "$RUN_DIR/sim.log"

grep -q "SCANCTRL11 LIVE SRAM PMBIST+BIRA READY PASS.*synthetic_ready_override=0" "$RUN_DIR/sim.log"
grep -q "SCANCTRL8B 339-FF MEMORY+TAP-TO-FUNCTIONAL-CAPTURE CUT PASS.*memory_state8=1 memory_state1=0 synthetic_ready_override=0" "$RUN_DIR/sim.log"
echo "[PASS] scanctrl11 E2E sign-off verified. Logs in $RUN_DIR"
