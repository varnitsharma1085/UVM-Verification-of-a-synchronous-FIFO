[README.md](https://github.com/user-attachments/files/36481657/README.md)
# UVM-Based Synchronous FIFO Verification

A SystemVerilog/UVM 1.2 verification environment for an 8-bit-wide, 16-entry synchronous FIFO. The repository contains the FIFO DUT, UVM testbench, functional coverage, SystemVerilog Assertions (SVA), directed corner-case traffic, constrained-random traffic, and an Xcelium regression flow.

> **Simulation status:** The source has been updated, but this package has not been compiled or run with Cadence Xcelium in the current environment. No regression pass count or functional-coverage percentage is claimed. Run the commands below on a machine with a licensed Xcelium installation and record the actual reports.

## Verification architecture

```mermaid
flowchart LR
  SEQ[Directed + constrained-random sequences] --> SQR[Sequencer]
  SQR --> DRV[Driver]
  DRV --> IF[Virtual interface]
  IF <--> DUT[Synchronous FIFO DUT]
  IF --> MON[Monitor]
  MON --> SB[Queue-based scoreboard]
  MON --> COV[Functional coverage]
  SVA[SVA assertions] -. observe .-> DUT
```

The monitor calculates read/write acceptance from the pre-edge flags, then samples output data, status flags, and occupancy after the DUT's nonblocking assignments. The scoreboard updates its reference queue using the accepted operations and compares the post-edge occupancy and read response.

## Test content

`fifo_base_test` runs:

1. **Directed sequence:** fill to full, attempt writes while full, simultaneous read/write while full, drain to empty, attempt reads while empty, simultaneous read/write while empty, and repeated complete fill/drain cycles to exercise pointer wraparound.
2. **Constrained-random sequence:** 300 weighted randomized read/write transactions followed by enough read attempts to drain the FIFO.

The transaction weights exercise idle, read-only, write-only, and simultaneous read/write requests. Random traffic is not a substitute for directed boundary tests; both are included.

## Run with Cadence Xcelium

Prerequisites:

- Cadence Xcelium with SystemVerilog Assertions and UVM support
- GNU Make
- `xrun` available in `PATH` (or set `XRUN=/path/to/xrun`)

Run one seed:

```bash
make uvm
```

Run the five-seed regression (seeds 11, 29, 47, 83, and 101):

```bash
make regress
```

Override test, seed, or verbosity:

```bash
make uvm TEST=fifo_base_test SEED=123 UVM_VERBOSITY=UVM_HIGH
```

Logs are written to `results/xrun_<test>_seed<seed>.log`. Coverage databases are written under `results/xcelium_cov_seed<seed>/`.

## What to inspect after simulation

- Each log should end without UVM errors or fatals.
- `FIFO_SUMMARY` should report accepted and rejected operations and a final model depth of zero.
- `FIFO_COVERAGE` reports the functional coverage percentage measured by the covergroup.
- Check the simulator's assertion report for assertion failures and cover-property hits.
- Inspect the Xcelium coverage database/report to identify uncovered bins; do not infer coverage closure from a successful simulation alone.

The Makefile regression target stops at the first failing seed. Preserve the logs and generated coverage reports as evidence. Do not put unexecuted or illustrative numbers in a resume.

## Repository layout

- `rtl/` — synthesizable FIFO DUT
- `tb/interfaces/` — interface and driver clocking block
- `tb/pkg/` — transaction, driver, monitor, agent, scoreboard, coverage, sequences, environment, and test
- `tb/assertions/` — protocol and occupancy assertions/cover properties
- `tb/top/` — DUT/testbench top and UVM configuration
- `sim/files.f` — Xcelium compilation order
- `docs/` — specification and verification plan
- `results/` — generated simulation artifacts (not pre-populated with fabricated results)

## Design contract

- `DEPTH` is a power of two and is 16 in this project.
- Data width is 8 bits.
- A read while empty is rejected.
- A write while full is rejected unless a simultaneous accepted read frees a location.
- Simultaneous read/write while empty accepts the write only; there is no fall-through bypass.
- Simultaneous read/write while full accepts both operations and returns the old head word.

