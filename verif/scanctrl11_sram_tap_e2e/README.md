# SCANCTRL11 - SRAM Behavioral Model + TAP End-to-End Verification

## Overview
Verifies the integrated Memory/BISR + TAP-to-Capture scan control path using a
dynamic SRAM behavioral model (replacing earlier SCANCTRL8B synthetic-ready checks).

## Frozen Snapshot Policy
This directory retains its own `rtl/` copy (including `rtl/capture_scalar.v`)
and `SHA256SUMS` as a self-contained frozen verification package independent of
top-level `rtl/dft/`. Keep `rtl/` unless `run.sh` and `SHA256SUMS` are updated together.

## How to Run
Requires Verilator, `make`, and `g++`. Build parallelism defaults to `JOBS=2`
to prevent OOM on 8 GB VMs:

    cd verif/scanctrl11_sram_tap_e2e
    JOBS=2 bash run.sh
