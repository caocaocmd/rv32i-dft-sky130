# ATPG Test Patterns

- `samples/` holds representative lightweight `.test` files (`jtag_tap_fsm`,
  `rv32i_uart`, `bira`, `rv32i_trap_ctrl`) for direct inspection in Git.
- Complete exported patterns (29 files across SA/LOC/LOS, ~50 MB uncompressed,
  including `bisr2_core_sa.test` and `rv32i_csr_tr.test`) are packaged in
  [rv32i-dft-sky130-patterns.zip](rv32i-dft-sky130-patterns.zip) in this directory.
- Note: `faultflow --export-patterns` writes pre-compaction vectors (`raw_vectors`),
  while `atpg/reports/*/*_coverage.rpt` lists reverse-compacted `vector_count`.
