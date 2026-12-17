# Verification Plan

## DUT configuration

| Parameter | Value |
|---|---:|
| Data width | 8 bits |
| FIFO depth | 16 entries |
| Clocking | Synchronous, active on rising edge |
| Reset | Asynchronous, active low |

## Stimulus plan

| Scenario | Stimulus | Expected behavior / checker |
|---|---|---|
| Reset | Assert active-low reset | Pointers/occupancy cleared; FIFO empty |
| Single write/read | Write one word, then read | Same word returned; scoreboard checks order |
| Fill | Write 16 words | FIFO reaches full; level is 16 |
| Overflow attempt | Write while full without read | Write rejected; level remains 16 |
| Drain | Read 16 words | FIFO becomes empty; data order preserved |
| Underflow attempt | Read while empty | Read rejected; `rd_valid` remains low |
| Simultaneous, partial | Read and write while partially occupied | Both accepted; occupancy unchanged |
| Simultaneous, full | Read and write while full | Both accepted; old head returned; occupancy stays full |
| Simultaneous, empty | Read and write while empty | Write accepted; read rejected; occupancy becomes one |
| Pointer wraparound | Multiple complete fill/drain cycles | Ordering and occupancy remain correct across pointer wrap |
| Random traffic | 300 weighted randomized operations | Scoreboard checks all accepted transactions |

## Scoreboard model

The scoreboard uses a SystemVerilog queue as a reference FIFO. It processes an accepted read first, then an accepted write. This ordering models the DUT's full simultaneous read/write behavior: the old head is returned and the new word occupies the freed slot. After each monitored cycle, the queue size is compared against the DUT's post-edge `level`.

The monitor captures request enables and pre-edge `full`/`empty` flags to determine acceptance. It then waits 1 ps after the active edge before sampling registered read data, `rd_valid`, status flags, and occupancy. This avoids comparing the updated reference queue against stale pre-NBA occupancy.

## Functional coverage

- Operation: idle, read-only, write-only, simultaneous read/write.
- Occupancy: empty, low, half, high, full.
- Status: empty, partial, full; impossible `full && empty` is illegal.
- Cross: operation versus FIFO status.

Review uncovered bins in the simulator coverage report. A covergroup being present in source does not mean coverage closure has been achieved.

## Assertions

The SVA module checks:

- `full` and `empty` are never simultaneously asserted.
- Occupancy remains in range.
- Empty implies zero occupancy; full implies occupancy equals depth.
- Reads while empty do not produce a valid response.
- Writes while full without a simultaneous read do not change occupancy.
- Accepted write data and valid read data are known (not X/Z).
- Occupancy transitions match accepted reads and writes.

Cover properties record simultaneous requests at full/empty and consecutive depth-sized write/read bursts. The testbench drives repeated fill/drain cycles to exercise pointer wraparound. The assertions intentionally verify the externally observable occupancy behavior rather than referencing DUT-internal pointer names.

## Regression and closure criteria

Run `make regress` on the licensed Xcelium host. For each seed:

- No UVM errors or fatals.
- No scoreboard data or occupancy mismatches.
- Final reference queue is empty.
- No assertion failures.
- Directed boundary scenarios are executed.
- Functional coverage bins are reviewed; report the actual measured percentage and any exclusions.

Do not claim a coverage percentage, assertion pass count, bug count, or regression result until it is present in an actual simulator report.
