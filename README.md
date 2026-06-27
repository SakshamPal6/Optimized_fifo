# Optimized Synchronous FIFO

A parameterized SystemVerilog synchronous FIFO designed for single-clock data buffering with simultaneous read/write support, occupancy tracking, programmable threshold flags, and error indication for overflow and underflow conditions.

This project is written for simulation and synthesis flows such as Vivado 2023.x and uses SystemVerilog-2012 constructs.

## Project Highlights

- **Simultaneous read and write**: Supports read and write requests in the same clock cycle, allowing the FIFO to maintain throughput without unnecessary stalls.
- **Write-enable based memory gating**: The memory array is updated only when a valid write transaction is accepted, reducing unnecessary switching activity on the write path.
- **Full and empty protection**: Internal enable logic prevents invalid count updates when the FIFO is full or empty.
- **Programmable almost-full and almost-empty flags**: Thresholds can be configured through `AF_THRESH` and `AE_THRESH`.
- **Occupancy counter**: Exposes the current FIFO fill level for monitoring, flow control, and debug.
- **Overflow and underflow indication**: Flags invalid write-to-full and read-from-empty attempts.
- **Fully parameterized data width and depth**: `DATA_W`, `DEPTH`, and threshold parameters make the design reusable across multiple buffering requirements.
- **Synchronous reset**: All pointer and count state is reset synchronously.
- **SystemVerilog verification environment**: Includes constrained-random stimulus, monitor, scoreboard, and waveform dumping.

## Repository Structure

```text
.
|-- design.sv
|-- tb.sv
|-- README.md
|-- docs
|   |-- ARCHITECTURE.md
|   |-- VERIFICATION.md
|   `-- RESULTS.md
|-- Waveforms
|-- Console Output
`-- Schematic & Utilization
```

## Design Files

| File | Description |
| --- | --- |
| `design.sv` | FIFO RTL, top-level wrapper, and FIFO interface definition. |
| `tb.sv` | SystemVerilog testbench with generator, driver, monitor, scoreboard, and test environment. |
| `docs/ARCHITECTURE.md` | Detailed explanation of the FIFO architecture and optimization choices. |
| `docs/VERIFICATION.md` | Verification strategy, testbench structure, and checked scenarios. |
| `docs/RESULTS.md` | Linked waveform, schematic, utilization, and console result images. |

## FIFO Interface

### Parameters

| Parameter | Default | Description |
| --- | ---: | --- |
| `DATA_W` | `8` | Width of `din` and `dout`. |
| `DEPTH` | `16` | Number of FIFO entries. |
| `AF_THRESH` | `12` | Occupancy level at which `almost_full` asserts. |
| `AE_THRESH` | `4` | Occupancy level at which `almost_empty` asserts. |

### Ports

| Port | Direction | Description |
| --- | --- | --- |
| `clk` | Input | Synchronous FIFO clock. |
| `rst` | Input | Synchronous reset. |
| `wr` | Input | Write request. |
| `din` | Input | Write data. |
| `rd` | Input | Read request. |
| `dout` | Output | Read data output. |
| `clr_err` | Input | Reserved for clearing sticky error behavior in a future revision. Current RTL does not use this signal. |
| `full` | Output | FIFO occupancy is equal to `DEPTH`. |
| `empty` | Output | FIFO occupancy is zero. |
| `almost_full` | Output | FIFO occupancy is greater than or equal to `AF_THRESH`. |
| `almost_empty` | Output | FIFO occupancy is less than or equal to `AE_THRESH`. |
| `overflow` | Output | Write attempted while full and no simultaneous read is accepted. |
| `underflow` | Output | Read attempted while empty and no simultaneous write is accepted. |
| `occupancy` | Output | Current number of valid entries in the FIFO. |

## Operation Summary

The FIFO uses a circular memory with independent write and read pointers. The internal accept signals are:

```systemverilog
assign wr_en = wr && (!full || rd);
assign rd_en = rd && (!empty || wr);
```

This means:

- A write is accepted when the FIFO is not full.
- A write is also accepted while full if a read is happening in the same cycle.
- A read is accepted when the FIFO is not empty.
- A read is also accepted while empty if a write is happening in the same cycle, allowing same-cycle bypass behavior.

The occupancy counter increments on write-only cycles, decrements on read-only cycles, and remains unchanged during simultaneous read/write cycles.

## Optimization Advantages

### 1. Simultaneous Read and Write

Traditional FIFO implementations may stall when the FIFO is full or empty, even if the opposite operation in the same cycle would make progress possible. This design allows both operations together, improving throughput in streaming and pipelined systems.

### 2. Write Gating for Lower Switching Activity

The memory write process only triggers when `wr_en` is active:

```systemverilog
always_ff @(posedge clk) begin
    if (wr_en)
        mem[wptr] <= din;
end
```

This avoids unnecessary memory-array updates and reduces switching on the write datapath.

### 3. Occupancy-Aware Flow Control

The `occupancy` output gives downstream control logic visibility into FIFO fill level. This is useful for throttling, packet buffering, DMA-style data movement, and debugging.

### 4. Programmable Threshold Flags

`almost_full` and `almost_empty` provide early warning before the FIFO reaches hard full or empty states. These flags are useful when upstream or downstream blocks need time to react.

### 5. Parameterized Reuse

The FIFO is not fixed to a single data width or depth. Pointer and counter widths are automatically derived using `$clog2`, making the design easier to reuse.

## Verification Overview

The included testbench runs randomized write, read, and simultaneous read/write operations. It monitors FIFO outputs, compares behavior against a reference queue model, and reports mismatches through the scoreboard.

Covered scenarios include:

- Reset behavior
- Write-only operation
- Read-only operation
- Simultaneous read/write operation
- Full and empty conditions
- Almost-full and almost-empty threshold behavior
- Overflow and underflow flag behavior
- Occupancy tracking

See [docs/VERIFICATION.md](docs/VERIFICATION.md) for more detail.

## Results and Visual Evidence

The repository includes waveform captures, console output screenshots, schematic output, and utilization screenshots.

See [docs/RESULTS.md](docs/RESULTS.md) for a gallery of the included result images.

## Quick Start

### Vivado/XSim Style Flow

1. Add `design.sv` and `tb.sv` to a Vivado simulation project.
2. Set `tb` as the simulation top module.
3. Run behavioral simulation.
4. Inspect `dump.vcd`, console output, and waveform signals.

### Generic Simulator Flow

Use a simulator with SystemVerilog support and compile both files:

```sh
# Example only; command may differ by simulator
xvlog -sv design.sv tb.sv
xelab tb
xsim tb -runall
```

## Current RTL Notes

- `overflow` and `underflow` are currently direct combinational indicators, not sticky latched flags.
- `clr_err` is present in the interface but is not consumed by the current RTL.
- `dout` includes combinational read/bypass behavior rather than a fully registered output path.

These are good future enhancement points if sticky error capture or strictly registered output timing is required.

## Suggested Future Improvements

- Add sticky overflow/underflow registers controlled by `clr_err`.
- Convert `dout` to a registered read-data path if one-cycle read latency is acceptable.
- Add formal assertions for count bounds, pointer wrap, and flag correctness.
- Add CI scripts for simulation automation.
- Add synthesis reports as text or markdown in addition to screenshots.

## License

No license file is currently included. Add a license before publishing if you want others to reuse or modify the design.
