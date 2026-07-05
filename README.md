# Terminal-Application

Modular UART core in synthesizable Verilog, intended for use in
Microchip Libero SoC projects (SmartFusion2, IGLOO2, PolarFire,
PolarFire SoC), but portable to any FPGA toolchain since it uses no
vendor primitives.

## Layout

```
rtl/
  uart_baud_gen.v   -- baud-rate tick generator (16x oversample)
  uart_tx.v         -- transmitter (start/data/parity/stop framing)
  uart_rx.v         -- receiver (mid-bit sampling, glitch rejection)
  uart_fifo.v        -- generic synchronous FIFO (TX/RX buffering)
  uart_top.v        -- top-level wrapper: wires the above together
                        behind a simple write/read-FIFO handshake
tb/
  tb_uart_top.v     -- self-checking loopback testbench (iverilog-ready)
constraints/
  uart_top.sdc      -- SDC timing constraints template
  uart_top.pdc      -- PDC physical/pin constraints template
docs/
  LIBERO_INTEGRATION.md -- step-by-step guide to importing this core
                            into a Libero SoC project
```

## Design

Each block in `rtl/` is a standalone module with a narrow, well-defined
port list -- you can use `uart_top.v` as-is, or drop down to
`uart_tx.v` / `uart_rx.v` / `uart_baud_gen.v` / `uart_fifo.v` directly if
you need a different host-side interface (e.g. AXI/APB instead of a
plain FIFO handshake).

Key parameters (all on `uart_top`, forwarded to the sub-modules):

| Parameter        | Default    | Notes                              |
|------------------|-----------:|-------------------------------------|
| `CLK_FREQ_HZ`    | 50,000,000 | System clock frequency              |
| `BAUD_RATE`      | 115200     | Serial baud rate                    |
| `DATA_BITS`      | 8          | Data bits per frame                 |
| `STOP_BITS`      | 1          | 1 or 2                              |
| `PARITY_MODE`    | 0          | 0=none, 1=even, 2=odd               |
| `TX_FIFO_DEPTH`  | 16         | Must be a power of two              |
| `RX_FIFO_DEPTH`  | 16         | Must be a power of two              |

`uart_top` also includes a 2-flop synchronizer on the incoming serial
line, and exposes `frame_error`, `parity_error`, and `rx_overrun` status
outputs.

## Quick simulation

```sh
iverilog -o sim tb/tb_uart_top.v rtl/uart_top.v rtl/uart_baud_gen.v \
                 rtl/uart_tx.v rtl/uart_rx.v rtl/uart_fifo.v
vvp sim
```

Expect `UART loopback test PASSED`.

## Using it in Libero

See [`docs/LIBERO_INTEGRATION.md`](docs/LIBERO_INTEGRATION.md) for the
full import / pin-assignment / constraints / simulation walkthrough.
