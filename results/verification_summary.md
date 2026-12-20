# Verification Results — Synopsys VCS

## 1. Run configuration

| Item | Value |
|---|---|
| Simulator | Synopsys VCS X-2025.06-SP1 |
| Verification methodology | UVM 1.2 |
| DUT | Synchronous FIFO |
| Data width | 8 bits |
| FIFO depth | 16 entries |
| Recorded simulation end time | 4,275,000 ps |
| Reported simulation CPU time | 0.730 s |

These values are transcribed from the recorded VCS run. This is a single-run result, not a multi-seed regression.

## 2. Scoreboard summary

| Metric | Result |
|---|---:|
| Accepted writes | 216 |
| Accepted reads | 216 |
| Rejected writes | 20 |
| Rejected reads | 17 |
| Data / occupancy mismatches | **0** |
| Final reference model depth | **0** |
| Scoreboard status | **PASS** |

The scoreboard uses a queue-based reference model. It checks accepted read data, accepted/rejected operations, pre-edge and post-edge occupancy, and consistency of the full/empty flags.

## 3. Functional coverage

<details>
<summary>Coverage overview</summary>

| Metric | Result |
|---|---:|
| Monitored transactions | 423 |
| Functional coverage | **100.00%** |

The 100.00% figure is the coverage percentage reported by the testbench's defined functional coverage model. It must not be interpreted as 100% RTL code coverage or formal proof.

</details>

### Request operation bins

| Operation | Samples |
|---|---:|
| Idle | 31 |
| Read-only | 156 |
| Write-only | 159 |
| Simultaneous read/write | 77 |
| **Total** | **423** |

### Pre-edge FIFO status bins

| Status | Samples |
|---|---:|
| Empty | 31 |
| Partial | 325 |
| Full | 67 |
| **Total** | **423** |

### Post-edge occupancy bins

| Occupancy class | Samples |
|---|---:|
| Empty | 31 |
| Low | 120 |
| Half | 13 |
| High | 192 |
| Full | 67 |
| **Total** | **423** |

### Accepted-operation bins

| Acceptance combination | Samples |
|---|---:|
| Neither accepted | 64 |
| Read-only accepted | 143 |
| Write-only accepted | 143 |
| Both accepted | 73 |
| **Total** | **423** |

### Operation × pre-edge status cross

Columns are ordered: empty / partial / full.

| Request operation | Empty | Partial | Full |
|---|---:|---:|---:|
| Idle | 3 | 21 | 7 |
| Read-only | 13 | 123 | 20 |
| Write-only | 11 | 128 | 20 |
| Simultaneous read/write | 4 | 53 | 20 |

## 4. SVA cover-property observations

The VCS output reported 427 sampling attempts for each listed cover property. The match column below is the number of observed cover hits, **not** the number of assertion passes.

| Cover property | Hits |
|---|---:|
| Simultaneous read/write at full | 20 |
| Simultaneous read/write at empty | 4 |
| Simultaneous read/write at partial occupancy | 53 |
| Consecutive depth-sized writes | 3 |
| Consecutive depth-sized reads | 5 |
| Overflow attempt | 20 |
| Underflow attempt | 17 |
| Normal write | 139 |
| Normal read | 143 |
| Reset asserted | 4 |
| Reset released | 1 |

The saved output excerpt does not provide a dedicated assertion-failure summary. Therefore this report records the cover hits but does not convert them into an assertion pass count.

## 5. UVM report summary

| UVM severity | Count |
|---|---:|
| UVM_INFO | 29 |
| UVM_WARNING | 0 |
| UVM_ERROR | 0 |
| UVM_FATAL | 0 |

## 6. Result interpretation

**The recorded run passed the scoreboard checks:** all reported accepted reads/writes balanced, the reference queue drained to zero, and no scoreboard mismatch was reported. The UVM report contained no warnings, errors, or fatals. The functional coverage model reported 100.00%.

This is meaningful evidence that the exercised scenarios behaved as expected. It is not proof that every possible FIFO behavior is correct. In particular:

- Functional coverage is limited to the bins and crosses implemented in the testbench.
- SVA cover hits indicate stimulus observations, not assertion-pass counts.
- No RTL line, branch, toggle, or FSM coverage percentage is reported here.
- Only one run is documented; additional seeds are still useful.

## 7. Recommended follow-up

1. Preserve the full VCS transcript with this summary.
2. Run multiple seeds and compare scoreboard/coverage reports.
3. Inspect the VCS assertion summary independently and record any failures.
4. Collect RTL code coverage separately if supported by the simulator setup.
5. Perform a controlled fault-injection test on a separate copy of the RTL and confirm that the scoreboard/assertions detect the injected defect.
