// uart_top.v
//
// Top-level UART core: baud generator + transmitter + receiver, each
// buffered by its own small FIFO, behind a simple write/read handshake.
// This is the module to instantiate directly in a Libero SmartDesign
// (or plain HDL) design -- see docs/LIBERO_INTEGRATION.md.
//
// Host write side (transmit):
//   Assert wr_en with wr_data for one clock to enqueue a byte.
//   tx_fifo_full is high when the TX FIFO cannot accept another byte.
//
// Host read side (receive):
//   rd_data shows the next received byte whenever rx_fifo_empty is low.
//   Assert rd_en for one clock to pop it (first-word-fall-through).
//
// The building blocks (uart_baud_gen, uart_tx, uart_rx, uart_fifo) are
// standalone modules and can be wired up differently if this exact
// FIFO handshake does not fit a given design.

module uart_top #(
    parameter integer CLK_FREQ_HZ   = 50_000_000,
    parameter integer BAUD_RATE     = 115200,
    parameter integer DATA_BITS     = 8,
    parameter integer STOP_BITS     = 1,  // 1 or 2
    parameter integer PARITY_MODE   = 0,  // 0 = none, 1 = even, 2 = odd
    parameter integer TX_FIFO_DEPTH = 16, // power of two
    parameter integer RX_FIFO_DEPTH = 16  // power of two
) (
    input  wire                  clk,
    input  wire                  rst_n,

    // Serial pins
    input  wire                  rx_serial,
    output wire                  tx_serial,

    // Transmit (write) side
    input  wire                  wr_en,
    input  wire [DATA_BITS-1:0]  wr_data,
    output wire                  tx_fifo_full,

    // Receive (read) side
    input  wire                  rd_en,
    output wire [DATA_BITS-1:0]  rd_data,
    output wire                  rx_fifo_empty,

    // Status
    output wire                  frame_error,
    output wire                  parity_error,
    output wire                  rx_overrun
);

    // ---------------------------------------------------------------
    // Bit-rate tick
    // ---------------------------------------------------------------
    wire s_tick;

    uart_baud_gen #(
        .CLK_FREQ_HZ (CLK_FREQ_HZ),
        .BAUD_RATE   (BAUD_RATE),
        .OVERSAMPLE  (16)
    ) u_baud_gen (
        .clk   (clk),
        .rst_n (rst_n),
        .tick  (s_tick)
    );

    // ---------------------------------------------------------------
    // Input synchronizer -- rx_serial comes from an external device
    // with no fixed phase relationship to clk.
    // ---------------------------------------------------------------
    reg rx_sync_0, rx_sync_1;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_sync_0 <= 1'b1;
            rx_sync_1 <= 1'b1;
        end else begin
            rx_sync_0 <= rx_serial;
            rx_sync_1 <= rx_sync_0;
        end
    end

    // ---------------------------------------------------------------
    // Transmit path
    // ---------------------------------------------------------------
    wire                  tx_fifo_empty;
    wire [DATA_BITS-1:0]  tx_fifo_rd_data;
    wire                  tx_busy;
    wire                  tx_done_tick;
    reg                   tx_start;
    reg                   tx_fifo_rd_en;

    uart_fifo #(
        .DATA_WIDTH (DATA_BITS),
        .FIFO_DEPTH (TX_FIFO_DEPTH)
    ) u_tx_fifo (
        .clk     (clk),
        .rst_n   (rst_n),
        .wr_en   (wr_en),
        .wr_data (wr_data),
        .rd_en   (tx_fifo_rd_en),
        .rd_data (tx_fifo_rd_data),
        .full    (tx_fifo_full),
        .empty   (tx_fifo_empty)
    );

    // Pop one byte whenever the transmitter is idle and data is waiting
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tx_fifo_rd_en <= 1'b0;
            tx_start      <= 1'b0;
        end else begin
            tx_fifo_rd_en <= 1'b0;
            tx_start      <= 1'b0;
            if (!tx_busy && !tx_fifo_empty) begin
                tx_fifo_rd_en <= 1'b1;
                tx_start      <= 1'b1;
            end
        end
    end

    uart_tx #(
        .DATA_BITS   (DATA_BITS),
        .STOP_BITS   (STOP_BITS),
        .PARITY_MODE (PARITY_MODE)
    ) u_tx (
        .clk          (clk),
        .rst_n        (rst_n),
        .s_tick       (s_tick),
        .tx_start     (tx_start),
        .tx_data      (tx_fifo_rd_data),
        .tx_busy      (tx_busy),
        .tx_done_tick (tx_done_tick),
        .tx           (tx_serial)
    );

    // ---------------------------------------------------------------
    // Receive path
    // ---------------------------------------------------------------
    wire [DATA_BITS-1:0] rx_data;
    wire                 rx_done_tick;
    wire                 rx_fifo_full;

    uart_rx #(
        .DATA_BITS   (DATA_BITS),
        .STOP_BITS   (STOP_BITS),
        .PARITY_MODE (PARITY_MODE)
    ) u_rx (
        .clk          (clk),
        .rst_n        (rst_n),
        .s_tick       (s_tick),
        .rx           (rx_sync_1),
        .rx_data      (rx_data),
        .rx_done_tick (rx_done_tick),
        .frame_error  (frame_error),
        .parity_error (parity_error)
    );

    uart_fifo #(
        .DATA_WIDTH (DATA_BITS),
        .FIFO_DEPTH (RX_FIFO_DEPTH)
    ) u_rx_fifo (
        .clk     (clk),
        .rst_n   (rst_n),
        .wr_en   (rx_done_tick),
        .wr_data (rx_data),
        .rd_en   (rd_en),
        .rd_data (rd_data),
        .full    (rx_fifo_full),
        .empty   (rx_fifo_empty)
    );

    assign rx_overrun = rx_done_tick && rx_fifo_full;

endmodule
