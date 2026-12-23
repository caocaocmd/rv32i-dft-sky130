#!/usr/bin/env bash
set -euo pipefail
if [ "$#" -lt 3 ]; then
  echo "Usage: $0 <top> <rtl_path> <chains> [modes: sa|loc|los|comb]"
  exit 1
fi
TOP="$1"; RTL_ARG="$2"; CHAINS="$3"; MODES="${4:-sa loc los}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
FAULTFLOW_HOME="${FAULTFLOW_HOME:-$HOME/eda/dft/faultflow}"
FF_PY="${FAULTFLOW_PYTHON:-$FAULTFLOW_HOME/venv/bin/python}"
FF=("$FF_PY" "$FAULTFLOW_HOME/ff.py")
WORK_ROOT="${ATPG_WORK_DIR:-$REPO_ROOT/atpg_work}"
SIM_THREADS="${SIM_THREADS:-2}"
MAX_ROUNDS="${MAX_ROUNDS:-5}"
THRESHOLD="${THRESHOLD:-95.0}"
YOSYS_VER="$(yosys -V | awk '{print $2}')"
NETLIST="$(realpath "$RTL_ARG" 2>/dev/null || realpath "$REPO_ROOT/$RTL_ARG")"

run_one() {
  local mode="$1"
  local workdir="$WORK_ROOT/$mode"
  local m_cfg="stuck_at" m_cli="stuck-at" launch="loc" col="true"
  local scan_args=(--scan)
  [ "$mode" = "loc" ]  && { m_cfg="transition"; m_cli="transition"; launch="loc"; col="false"; }
  [ "$mode" = "los" ]  && { m_cfg="transition"; m_cli="transition"; launch="los"; col="false"; }
  [ "$mode" = "comb" ] && { scan_args=(); }
  mkdir -p "$workdir/runs"
  local cfg="$workdir/${TOP}_${mode}.ofs" log="$workdir/runs/${TOP}_${mode}.log"
  cat << CFG > "$cfg"
[design]
netlist   = $NETLIST
top       = $TOP
cell_lib  = $FAULTFLOW_HOME/cells/sky130/sky130_fd_sc_hd.json
liberty   = $FAULTFLOW_HOME/cells/sky130/sky130_fd_sc_hd__tt_025C_1v80.lib
yosys_ver = $YOSYS_VER
[fault_model]
model                = $m_cfg
launch               = $launch
collapsing           = $col
include_clock_faults = false
include_reset_faults = false
[simulation]
unsupported_cells = fail
verify            = false
verify_tool       = iverilog
verilog_models    = $FAULTFLOW_HOME/cells/sky130/sky130_fd_sc_hd.v
sim_threads       = $SIM_THREADS
[atpg]
tool                 = native
mode                 = comb
output               = patterns.test
random_vectors       = 32
random_stop_coverage = 85.0
sat_conflict_limit   = 50000
max_rounds           = $MAX_ROUNDS
sat_timeout_seconds  = 3
sat_timeout_schedule = 1,3,10
compaction           = reverse
pack_orders          = 1
order_by_cone_size   = true
cone_restrict        = true
incremental_sat      = false
fault_drop_sat       = true
workers              = 1
preflight            = false
easy_fault_reserve   = 2
[report]
output    = coverage.rpt
threshold = $THRESHOLD
[scan]
chains           = $CHAINS
max_chain_length =
scan_in          = scan_in
scan_out         = scan_out
scan_enable      = scan_en
run_techmap      = true
CFG
  (
    cd "$workdir"; rm -rf "output/$TOP"
    "${FF[@]}" init --top "$TOP" -c "$cfg" > "$log" 2>&1
    if [ "${#scan_args[@]}" -gt 0 ]; then
      "${FF[@]}" scan --top "$TOP" -c "$cfg" --techmap >> "$log" 2>&1
      "${FF[@]}" scan-check --top "$TOP" -c "$cfg" >> "$log" 2>&1
    fi
    "${FF[@]}" sim --top "$TOP" -c "$cfg" ${scan_args[@]+"${scan_args[@]}"} \
      --model "$m_cli" --export-patterns "runs/${TOP}_${mode}.test" 2>&1 | tee -a "$log"
  )
  cp "$workdir/output/$TOP/coverage.rpt" "$workdir/runs/${TOP}_${mode}_coverage.rpt"
}
for m in $MODES; do run_one "$m"; done
