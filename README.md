# UVM-Based Synchronous FIFO Verification

A self-checking **SystemVerilog / UVM 1.2 verification environment** for a synchronous FIFO with a 16-entry depth and 8-bit data width.

The project combines directed corner-case testing, constrained-random stimulus, a queue-based reference scoreboard, functional coverage, and SystemVerilog Assertions (SVA).

> **Latest recorded simulation:** Synopsys VCS X-2025.06-SP1 with UVM 1.2. The run completed with 100.00% coverage for the functional coverage model defined by this testbench, zero scoreboard mismatches, and zero UVM warnings/errors/fatals. See [the detailed results](results/verification_summary.md). This is functional coverage, not RTL code coverage or formal verification.

## Highlights

- 8-bit data width and 16-entry FIFO depth.
- UVM sequence item, sequencer, driver, monitor, agent, environment, and test.
- Directed tests for full, empty, simultaneous read/write, overflow/underflow attempts, and pointer wraparound.
- 300 weighted constrained-random transactions followed by a drain phase.
- Reference-model scoreboard checks read data ordering, accepted/rejected operations, occupancy, and status flags.
- Functional coverage for operation types, pre-edge FIFO status, post-edge occupancy, acceptance combinations, and operation/status cross coverage.
- SVA checks for legal occupancy, flag consistency, accepted-operation accounting, and invalid read/write attempts; cover properties track important corner cases.

## Verification architecture

```mermaid
flowchart LR
  SEQ[Directed + constrained-random sequences] --> SQR[Sequencer]
  SQR --> DRV[Driver]
  DRV --> IF[Virtual interface]
  IF <--> DUT[Synchronous FIFO DUT]
  IF --> MON[Monitor]
  MON --> SB[Reference-model scoreboard]
  MON --> COV[Functional coverage]
  SVA[SVA assertions and cover properties] -. observe .-> DUT
```

The monitor records request enables and FIFO flags before the active edge to determine whether each read/write is accepted. It then samples registered response data, status flags, and occupancy after the DUT's nonblocking assignments. The scoreboard updates its reference queue using the accepted operations and compares the resulting state with the DUT.

## Repository structure

| Path | Purpose |
|---|---|
| `rtl/sync_fifo.sv` | FIFO RTL implementation |
| `tb/interfaces/fifo_if.sv` | Interface and driver clocking block |
| `tb/pkg/fifo_uvm_pkg.sv` | UVM transaction, driver, monitor, scoreboard, coverage, sequences, environment, and test |
| `tb/assertions/sync_fifo_sva.sv` | Assertions and cover properties |
| `tb/top/tb_top.sv` | Clock/reset generation, DUT wiring, SVA instance, and UVM start |
| `sim/files.f` | Source compilation order |
| `docs/verification_plan.md` | Verification scenarios, checking strategy, and closure criteria |
| `results/verification_summary.md` | Recorded VCS run summary and coverage details |

## DUT behavior / design contract

- FIFO depth is 16 entries; data width is 8 bits.
- Read and write operations are synchronous to the rising clock edge.
- A read request while empty is rejected.
- A write request while full is rejected unless a simultaneous accepted read frees a location.
- Simultaneous read/write while partially occupied accepts both operations and preserves occupancy.
- Simultaneous read/write while full returns the old head item and accepts the new write into the freed slot.
- Simultaneous read/write while empty accepts the write only; there is no fall-through bypass.
- Reset is active-low and asynchronous.

## Test scenarios

1. Reset and empty-state initialization.
2. Fill the FIFO to capacity.
3. Attempt writes while full.
4. Simultaneous read/write while full.
5. Drain the FIFO and verify ordering.
6. Attempt reads while empty.
7. Simultaneous read/write while empty.
8. Simultaneous read/write while partially occupied.
9. Repeated fill/drain cycles to exercise pointer wraparound.
10. Weighted constrained-random traffic followed by a guaranteed drain.

## Running the project

The recorded run was executed using **Synopsys VCS with UVM 1.2** in an EDA Playground environment. To reproduce it, select a VCS simulator and UVM 1.2, provide the RTL, interface, assertion module, UVM package, and top-level testbench in the compilation order shown in `sim/files.f`, then run the simulation.

For a local VCS installation, use the equivalent VCS compile/elaboration flow for your installation and ensure that the UVM 1.2 library and SystemVerilog Assertions are enabled. The exact command-line options can vary by VCS installation and license setup; no unverified Makefile/Xcelium command is advertised here.

## Recorded result snapshot

| Metric | Recorded result |
|---|---:|
| Functional coverage | **100.00%** |
| Monitored transactions | 423 |
| Accepted writes / reads | 216 / 216 |
| Rejected writes / reads | 20 / 17 |
| Scoreboard mismatches | **0** |
| Final reference queue depth | **0** |
| UVM warnings / errors / fatals | **0 / 0 / 0** |

The coverage percentage applies only to the covergroup and bins defined in this testbench. It does not represent statement, branch, toggle, FSM, or code coverage of the RTL. The SVA cover-property hit counts are reported separately; they are not assertion pass counts. Refer to [results/verification_summary.md](results/verification_summary.md) for the detailed breakdown and interpretation.

## Limitations and next steps

- The recorded result is one simulation run; additional seeds and regression runs should be recorded separately.
- RTL code coverage has not been reported.
- A clean scoreboard result does not prove all possible FIFO behaviors.
- A deliberate fault-injection test and additional randomized seeds would provide stronger evidence of checker effectiveness and robustness.

## License

Add a license file if you intend to distribute this project under a specific open-source license.
