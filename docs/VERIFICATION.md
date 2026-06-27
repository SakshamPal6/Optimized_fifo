# Verification

## Verification Goal

The verification environment validates that the FIFO correctly accepts write, read, and simultaneous read/write operations while maintaining correct occupancy, data ordering, status flags, and error indication.

## Testbench Structure

The testbench in `tb.sv` uses a class-based SystemVerilog environment:

| Component | Purpose |
| --- | --- |
| `transaction` | Randomized operation object containing write/read controls and observed FIFO fields. |
| `generator` | Produces randomized transactions. |
| `driver` | Drives FIFO inputs onto the interface. |
| `monitor` | Samples FIFO activity and outputs. |
| `scoreboard` | Compares observed FIFO behavior against expected behavior. |
| `environment` | Connects all components and controls the test sequence. |
| `tb` | Top-level simulation module, clock generation, DUT instantiation, and waveform dumping. |

## Stimulus

The generator randomizes operations with the following operation categories:

| Operation | Meaning |
| --- | --- |
| Write | `wr = 1`, `rd = 0` |
| Read | `wr = 0`, `rd = 1` |
| Read/write | `wr = 1`, `rd = 1` |

The active test currently runs 400 randomized transactions to exercise normal and boundary behavior.

## Checked Behavior

The scoreboard checks:

- Data ordering for FIFO reads
- Simultaneous read/write behavior
- Queue overflow protection
- Queue underflow protection
- Overflow flag behavior
- Underflow flag behavior
- Occupancy-derived full and empty behavior

## Important Scenarios

### Reset

The driver holds reset active for multiple clock cycles. After reset:

- Pointers should be cleared.
- Occupancy should return to zero.
- `empty` should assert.
- `full` should deassert.

### Write Until Almost Full / Full

Write transactions increase occupancy. When occupancy reaches `AF_THRESH`, `almost_full` should assert. When occupancy reaches `DEPTH`, `full` should assert.

### Read Until Almost Empty / Empty

Read transactions decrease occupancy. When occupancy falls to or below `AE_THRESH`, `almost_empty` should assert. When occupancy reaches zero, `empty` should assert.

### Simultaneous Read and Write

During a valid simultaneous operation, the FIFO should preserve throughput and keep occupancy stable. This is one of the main design advantages.

### Overflow

If a write is requested while the FIFO is full and no read is requested, `overflow` should assert.

### Underflow

If a read is requested while the FIFO is empty and no write is requested, `underflow` should assert.

## Waveform Dump

The testbench generates a VCD file:

```systemverilog
$dumpfile("dump.vcd");
$dumpvars;
```

This can be opened in waveform viewers that support VCD files.

## Coverage Notes

The file includes commented coverage code for future expansion. Useful coverage points include:

- `full`
- `empty`
- `almost_full`
- `almost_empty`
- `overflow`
- `underflow`
- `occupancy`
- Cross coverage between `wr`, `rd`, and FIFO status flags

## Recommended Verification Enhancements

- Enable and refine functional coverage.
- Add assertions for count limits: `occupancy <= DEPTH`.
- Add assertions for flag correctness.
- Add directed tests for boundary cases around `AF_THRESH` and `AE_THRESH`.
- Add directed empty simultaneous read/write bypass test.
- Add regression scripts for repeatable simulator execution.
