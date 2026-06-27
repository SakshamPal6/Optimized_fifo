# Architecture

## Overview

The FIFO is a synchronous, single-clock circular buffer. It stores incoming data in an internal memory array and uses separate write and read pointers to track where the next write and read will occur.

The design is optimized for practical hardware use by allowing simultaneous read/write transactions, exposing occupancy information, and generating programmable threshold flags for flow control.

## Block Diagram

```mermaid
flowchart LR
    DIN[din] --> MEM[Memory Array]
    WR[wr] --> CTRL[Control Logic]
    RD[rd] --> CTRL
    CTRL --> WREN[wr_en]
    CTRL --> RDEN[rd_en]
    WREN --> WPTR[Write Pointer]
    RDEN --> RPTR[Read Pointer]
    WPTR --> MEM
    RPTR --> MEM
    MEM --> DOUT[dout]
    CTRL --> CNT[Occupancy Counter]
    CNT --> FLAGS[full / empty / almost flags]
    CTRL --> ERR[overflow / underflow]
```

## Core Modules

### `fifo_opt`

Main FIFO implementation. It contains:

- Internal memory array
- Write pointer
- Read pointer
- Occupancy counter
- Write/read accept logic
- Status and error flag logic

### `fifo_top`

Wrapper around `fifo_opt`. It exposes the project top-level interface used by the testbench.

### `fifo_if`

SystemVerilog interface used by the testbench to group FIFO signals.

## Pointer and Counter Structure

The FIFO uses:

- `wptr`: points to the next write location.
- `rptr`: points to the next read location.
- `cnt`: tracks the number of valid FIFO entries.

Pointer width is derived from `DEPTH`:

```systemverilog
localparam int PTR_W = (DEPTH <= 1) ? 1 : $clog2(DEPTH);
localparam int CNT_W = PTR_W + 1;
```

The counter is one bit wider than the pointer so it can represent all values from `0` to `DEPTH`.

## Read and Write Acceptance

The design separates request signals from accepted transaction signals.

```systemverilog
assign wr_en = wr && (!full || rd);
assign rd_en = rd && (!empty || wr);
```

This prevents illegal standalone operations while still allowing forward progress during simultaneous operations.

## Simultaneous Read and Write Behavior

When `wr` and `rd` are both asserted:

- The write pointer advances if `wr_en` is true.
- The read pointer advances if `rd_en` is true.
- The occupancy count remains unchanged.

This is valuable for streaming datapaths where data is continuously entering and leaving the FIFO.

## Empty-Cycle Bypass

The current RTL supports a bypass-like path when the FIFO is empty and both read and write are accepted in the same cycle:

```systemverilog
else if (empty && wr_en && rd_en)
    dout = din;
```

This allows newly written data to be visible on the read side during an empty simultaneous read/write event.

## Status Flags

| Flag | Assertion Condition |
| --- | --- |
| `full` | `cnt == DEPTH` |
| `empty` | `cnt == 0` |
| `almost_full` | `cnt >= AF_THRESH` |
| `almost_empty` | `cnt <= AE_THRESH` |

These flags are based on the current occupancy counter value.

## Error Indicators

| Signal | Assertion Condition |
| --- | --- |
| `overflow` | `wr && full && !rd` |
| `underflow` | `rd && empty && !wr` |

In the current RTL, these are immediate indicators. They are not sticky latched status bits.

## Optimization Summary

| Optimization | Benefit |
| --- | --- |
| Simultaneous read/write acceptance | Maintains throughput under continuous traffic. |
| Write enable gating | Reduces unnecessary memory write switching. |
| Occupancy counter | Gives exact fill-level visibility. |
| Threshold flags | Enables early backpressure and early refill decisions. |
| Parameterized sizing | Makes the FIFO reusable across multiple data widths and depths. |

## Implementation Notes

- `DATA_W` and `DEPTH` should be selected according to the target buffering requirement.
- `AF_THRESH` should usually be set below `DEPTH` to give upstream logic enough time to stop sending data.
- `AE_THRESH` should usually be set above `0` to give downstream logic enough time to request more data.
- If the design is used in a strict timing environment, review whether the combinational `dout` path should be converted into a registered output.
