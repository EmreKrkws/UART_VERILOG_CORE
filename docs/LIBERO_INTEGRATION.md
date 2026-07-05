# Using this UART core in Libero SoC

These steps target Microchip **Libero SoC** (SmartFusion2, IGLOO2,
PolarFire, PolarFire SoC families). The core is plain, synthesizable
Verilog-2001 with no vendor primitives, so it works with any Libero flow
(Synplify Pro or Synopsys Synplify synthesis).

## 1. Add the source files to your project

1. `File -> New Project` (or open an existing one) and pick your target
   die/package.
2. `Project -> Import Files...` (or drag-and-drop into the **Files** tab)
   and add every file under `rtl/`:
   - `uart_baud_gen.v`
   - `uart_tx.v`
   - `uart_rx.v`
   - `uart_fifo.v`
   - `uart_top.v`
3. Libero adds them to the **HDL Source Files** folder automatically.
   `uart_top.v` is the module you instantiate; the other four are its
   internal building blocks.

## 2. Instantiate the core

**Option A -- HDL only:** if your design's top level is itself Verilog,
instantiate `uart_top` directly, e.g.:

```verilog
uart_top #(
    .CLK_FREQ_HZ (50_000_000),
    .BAUD_RATE   (115200),
    .DATA_BITS   (8),
    .STOP_BITS   (1),
    .PARITY_MODE (0)
) u_uart (
    .clk           (clk),
    .rst_n         (rst_n),
    .rx_serial     (uart_rxd),
    .tx_serial     (uart_txd),
    .wr_en         (tx_wr_en),
    .wr_data       (tx_wr_data),
    .tx_fifo_full  (tx_fifo_full),
    .rd_en         (rx_rd_en),
    .rd_data       (rx_rd_data),
    .rx_fifo_empty (rx_fifo_empty),
    .frame_error   (uart_frame_err),
    .parity_error  (uart_parity_err),
    .rx_overrun    (uart_overrun)
);
```

**Option B -- SmartDesign:** right-click `uart_top` in the Files tab and
choose `Create HDL+ / Add to SmartDesign Catalog` (name varies by Libero
version) so it appears as a draggable block in the SmartDesign canvas.
Double-clicking the block lets you edit the parameters (`CLK_FREQ_HZ`,
`BAUD_RATE`, `DATA_BITS`, etc.) from the GUI. Wire `clk`/`rst_n` to your
system clock and reset nets, and connect `rx_serial`/`tx_serial` to
top-level ports or an I/O pad component.

## 3. Assign pins

Open `Design -> I/O Editor` (or `Die -> Package Pins`) and assign
`rx_serial`, `tx_serial`, `clk`, and `rst_n` to physical package pins,
matching your board's UART transceiver / USB-serial bridge. The
`constraints/uart_top.pdc` file has a commented-out template using
`set_io` if you prefer to script this instead of using the GUI; add it
to the project's **Constraint Files -> Physical (PDC)** list.

## 4. Add timing constraints

Add `constraints/uart_top.sdc` to **Constraint Files -> Timing (SDC)**
in the `Constraints` tab. Edit the `create_clock -period` value to match
your actual clock frequency -- it must agree with the `CLK_FREQ_HZ`
parameter passed to `uart_top`, since that parameter is what the RTL
uses to derive the baud-rate divider.

## 5. Simulate

`tb/tb_uart_top.v` is a self-checking loopback testbench (two `uart_top`
instances cross-wired TX-to-RX) that runs standalone with no vendor
libraries:

```sh
iverilog -o sim tb/tb_uart_top.v rtl/uart_top.v rtl/uart_baud_gen.v \
                 rtl/uart_tx.v rtl/uart_rx.v rtl/uart_fifo.v
vvp sim
```

To run it inside Libero instead (ModelSim/QuestaSim flow): open
`Design -> Simulation`, set `tb_uart_top` as the **Simulation top
level**, make sure all `rtl/*.v` and `tb/tb_uart_top.v` files are in the
project, and click `Simulate`.

## 6. Synthesize, Place & Route, Generate Programming File

Run the standard Libero flow: `Synthesize -> Place and Route -> Generate
Programming File`. No special synthesis attributes or vendor macros are
required.

## Adapting the core

- **Changing baud rate / clock:** just change the `CLK_FREQ_HZ` and
  `BAUD_RATE` parameters on `uart_top` -- `uart_baud_gen.v` derives the
  divider automatically.
- **8N1 vs. parity/2-stop-bit framing:** set `PARITY_MODE` (0/1/2 for
  none/even/odd) and `STOP_BITS` (1 or 2).
- **FIFO depth:** `TX_FIFO_DEPTH` / `RX_FIFO_DEPTH` (must be powers of
  two).
- **Different host interface (e.g. AXI, APB, a register file):** don't
  modify `uart_top.v` -- instead instantiate `uart_tx.v`, `uart_rx.v`,
  `uart_baud_gen.v` and `uart_fifo.v` directly in a new wrapper. Each
  module is self-contained and has no dependency on the others beyond
  the ports shown in `uart_top.v`.
