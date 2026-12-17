# Verification Results

## Current status

This repository contains the UVM testbench and the directed/random stimulus, scoreboard, coverage, and SVA updates. **A full Cadence Xcelium simulation has not been run as part of preparing this ZIP.** Therefore, there are currently no verified UVM regression pass counts, assertion pass counts, or functional-coverage percentages to report.

## How to generate results

Run on a host with Cadence Xcelium and UVM support:

```bash
make uvm
make regress
```

For each run, retain:

- `results/xrun_fifo_base_test_seed<seed>.log`
- `results/xcelium_cov_seed<seed>/` coverage database
- Simulator assertion and functional-coverage reports

Record actual results below after execution:

| Metric | Measured result |
|---|---|
| Regression seeds passed | Not run |
| Regression seeds failed | Not run |
| UVM errors/fatals | Not run |
| Scoreboard mismatches | Not run |
| Assertion failures | Not run |
| Functional coverage | Not measured |
| Accepted writes/reads | Not measured |
| Rejected writes/reads | Not measured |

Do not replace these placeholders with estimates. Use only simulator-generated results in project documentation and resume claims.
