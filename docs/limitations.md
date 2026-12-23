# Scope & Engineering Limitations

1. **Hierarchical vs. Full-Chip**: `100.000% TC` applies per audited block under its fault model and exclusion policy (clock, reset, scan-internal, and SAT-proven redundant faults excluded from TC denominator), not flat full-chip 100% FC. Regular arrays (`regfile`, Bayes BPU tables) and top-level glue were not run flat due to 7.7 GiB VM RAM limits.
2. **Remaining 15 SA Faults**: `rv32i_csr` (13 UD) and `rv32i_trap_ctrl` (2 UD) stopped as `never_attempted` at `max_rounds=5` (`atpg_timeout=0`), not untestable.
3. **LOS Timing Trade-off**: LOS lifts weighted transition FC by +26.883% on write-enable-heavy blocks, but silicon implementation requires at-speed timing closure on `scan_en` (or pipelined `scan_en`); otherwise flows revert to LOC or hybrid LOC/LOS.
4. **Static PI Boundary**: Standalone block transition runs hold primary inputs static across V1->V2, leaving pass-through IO paths (e.g., `bisr_word_router`) redundant until driven by upstream FFs or IEEE 1500 WBR.
5. **Patterns & Signoff**: `--export-patterns` saves pre-compaction `raw_vectors`, while `.rpt` reports compacted `vector_count`. Runs used `verify=false` (internal simulator); external `iverilog` gate-level replay and shift/capture STA are needed before tape-out.
