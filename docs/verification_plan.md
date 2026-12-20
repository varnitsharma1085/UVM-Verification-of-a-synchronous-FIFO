# Verification Plan

## 1. DUT configuration

| Parameter | Value |
|---|---:|
| Data width | 8 bits |
| FIFO depth | 16 entries |
| Clocking | Synchronous, active on rising edge |
| Reset | Asynchronous, active low |

## 2. Stimulus and expected behavior

| Scenario | Stimulus | Expected behavior / checker |
|---|---|---|
| Reset | Assert active-low reset | Pointers and occupancy clear; FIFO becomes empty |
| Single write/read | Write one word, then read | Same word returned in order |
| Fill | Write 16 words | FIFO reaches full; level is 16 |
| Overflow attempt | Write while full without read | Write rejected; level remains 16 |
| Drain | Read until empty | FIFO becomes empty; data ordering preserved |
| Underflow attempt | Read while empty | Read rejected; no valid read response |
| Simultaneous, partial | Read and write while partially occupied | Both accepted; occupancy unchanged |
| Simultaneous, full | Read and write while full | Both accepted; old head returned; occupancy remains full |
| Simultaneous, empty | Read and write while empty | Write accepted; read rejected; occupancy becomes one |
| Pointer wraparound | Repeated complete fill/drain cycles | Ordering and occupancy remain correct across pointer wrap |
| Random traffic | 300 weighted randomized operations, then drain | Scoreboard checks accepted transactions and final queue emptiness |

## 3. UVM architecture and checking

- **Sequence item:** carries write/read requests and write data, plus monitor-observed response and status fields.
- **Sequencer / sequences:** generate directed boundary traffic and weighted constrained-random traffic.
- **Driver:** drives requests through the interface clocking block.
- **Monitor:** captures request enables and pre-edge flags, derives accepted operations, then samples post-edge response/status.
- **Scoreboard:** maintains a SystemVerilog queue as the reference FIFO; reads are popped before accepted writes are appended to correctly model simultaneous read/write at full.
- **Coverage subscriber:** samples operation type, pre-edge status, post-edge occupancy, acceptance combination, and operation × pre-edge-status cross.
- **SVA module:** checks externally visible FIFO invariants and records corner-case cover-property hits.

## 4. Functional coverage model

The functional coverage model includes:

- Request operation bins: idle, read-only, write-only, simultaneous read/write.
- Pre-edge status bins: empty, partial, full.
- Pre-edge occupancy and post-edge occupancy bins: empty, low, half, high, full.
- Accepted-operation bins: neither, read-only, write-only, both.
- Cross coverage: operation type × pre-edge FIFO status.

The recorded run reached 100.00% for the functional coverage model implemented in this testbench. This percentage is not RTL code coverage and does not establish exhaustive verification.

## 5. Assertions and cover properties

The assertion module checks:

- Full and empty are not asserted simultaneously.
- Occupancy remains within the configured depth.
- Empty implies zero occupancy; full implies occupancy equals depth.
- Reads while empty do not produce a valid response.
- Writes while full without an accepted simultaneous read do not change occupancy.
- Accepted write data and valid read data are not unknown.
- Occupancy transitions match accepted reads and writes.

Cover properties record simultaneous requests at full, empty, and partial occupancy; consecutive depth-sized write/read bursts; overflow and underflow attempts; normal reads/writes; and reset assertion/release.

**Interpretation:** cover-property hits show that a stimulus scenario occurred. They are not counts of assertion passes. Review the simulator assertion summary separately for failures.

## 6. Recorded run and closure criteria

The detailed recorded result is in [../results/verification_summary.md](../results/verification_summary.md). The observed run reported:

- 423 monitored transactions.
- 216 accepted writes and 216 accepted reads.
- 20 rejected writes and 17 rejected reads.
- Zero scoreboard mismatches and final reference queue depth of zero.
- 100.00% functional coverage for the defined functional coverage model.
- Zero UVM warnings, errors, and fatals.

For stronger closure, future regression runs should use multiple seeds, preserve complete logs, inspect simulator assertion failures independently, and collect RTL code coverage (line/statement, branch, toggle, and FSM where applicable). Do not infer code coverage from functional coverage.
