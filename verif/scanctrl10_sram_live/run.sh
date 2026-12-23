#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

TS=$(date +%Y%m%d_%H%M%S)
RUN_DIR="runs/$TS"
mkdir -p "$RUN_DIR"

iverilog -g2012 -s tb -o "$RUN_DIR/sim.vvp" *.v tb.sv

run_case() {
  local name=$1 scen=$2 fault=$3 expect_state=$4 expect_ready=$5
  local log="$RUN_DIR/${name}.log"
  echo "=== Running $name (scenario=$scen, inject_fault=$fault) ==="
  vvp "$RUN_DIR/sim.vvp" +scenario="$scen" +inject_fault="$fault" > "$log"
  grep -E "STATE|PROBE_COMPLETE|n_74531|n_115656|n_54648|n_54836" "$log"
  grep -q "final_state=${expect_state} test_ready=${expect_ready}" "$log" \
    && echo "[PASS] $name" \
    || { echo "[FAIL] $name"; exit 1; }
}

run_case "clean_s0" 0 0 "10" "1"
run_case "clean_s1" 1 0 "10" "1"
run_case "unrepairable_fault_s0" 0 1 "01" "0"

echo "All scanctrl10 checks PASSED. Logs in $RUN_DIR"
