// tb_uart_top.v
//
// Self-checking loopback testbench: two uart_top instances are cross
// wired (A's TX -> B's RX and B's TX -> A's RX). Bytes written into A's
// TX FIFO are checked against what pops out of B's RX FIFO.
//
// Run with:
//   iverilog -o sim tb/tb_uart_top.v rtl/uart_top.v rtl/uart_baud_gen.v \
//                    rtl/uart_tx.v rtl/uart_rx.v rtl/uart_fifo.v
//   vvp sim

`timescale 1ns/1ps

module tb_uart_top;

    localparam CLK_FREQ_HZ = 50_000_000;
    localparam BAUD_RATE   = 115200;
    localparam DATA_BITS   = 8;

    reg clk   = 1'b0;
    reg rst_n = 1'b0;

    wire line_a2b, line_b2a;

    reg                  a_wr_en;
    reg  [DATA_BITS-1:0] a_wr_data;
    wire                 a_tx_full;

    reg                  b_rd_en;
    wire [DATA_BITS-1:0] b_rd_data;
    wire                 b_rx_empty;
    wire                 b_frame_err, b_parity_err, b_overrun;

    uart_top #(
        .CLK_FREQ_HZ (CLK_FREQ_HZ),
        .BAUD_RATE   (BAUD_RATE),
        .DATA_BITS   (DATA_BITS)
    ) uart_a (
        .clk           (clk),
        .rst_n         (rst_n),
        .rx_serial     (line_b2a),
        .tx_serial     (line_a2b),
        .wr_en         (a_wr_en),
        .wr_data       (a_wr_data),
        .tx_fifo_full  (a_tx_full),
        .rd_en         (1'b0),
        .rd_data       (),
        .rx_fifo_empty (),
        .frame_error   (),
        .parity_error  (),
        .rx_overrun    ()
    );

    uart_top #(
        .CLK_FREQ_HZ (CLK_FREQ_HZ),
        .BAUD_RATE   (BAUD_RATE),
        .DATA_BITS   (DATA_BITS)
    ) uart_b (
        .clk           (clk),
        .rst_n         (rst_n),
        .rx_serial     (line_a2b),
        .tx_serial     (line_b2a),
        .wr_en         (1'b0),
        .wr_data       ({DATA_BITS{1'b0}}),
        .tx_fifo_full  (),
        .rd_en         (b_rd_en),
        .rd_data       (b_rd_data),
        .rx_fifo_empty (b_rx_empty),
        .frame_error   (b_frame_err),
        .parity_error  (b_parity_err),
        .rx_overrun    (b_overrun)
    );

    // 50 MHz clock
    always #10 clk = ~clk;

    integer i;
    integer errors = 0;
    reg [DATA_BITS-1:0] test_bytes [0:3];

    task send_byte(input [DATA_BITS-1:0] data);
        begin
            @(posedge clk);
            a_wr_data <= data;
            a_wr_en   <= 1'b1;
            @(posedge clk);
            a_wr_en   <= 1'b0;
        end
    endtask

    task recv_and_check(input [DATA_BITS-1:0] expected);
        reg [DATA_BITS-1:0] got;
        begin
            wait (!b_rx_empty);
            @(posedge clk);
            got = b_rd_data;   // first-word-fall-through: valid before pop
            b_rd_en <= 1'b1;
            @(posedge clk);
            b_rd_en <= 1'b0;
            if (got !== expected) begin
                $display("[FAIL] expected=0x%0h got=0x%0h", expected, got);
                errors = errors + 1;
            end else begin
                $display("[PASS] byte=0x%0h received correctly", got);
            end
        end
    endtask

    initial begin
        a_wr_en   = 1'b0;
        a_wr_data = {DATA_BITS{1'b0}};
        b_rd_en   = 1'b0;

        test_bytes[0] = 8'h55;
        test_bytes[1] = 8'hA5;
        test_bytes[2] = 8'h00;
        test_bytes[3] = 8'hFF;

        rst_n = 1'b0;
        repeat (5) @(posedge clk);
        rst_n = 1'b1;
        repeat (5) @(posedge clk);

        for (i = 0; i < 4; i = i + 1) begin
            send_byte(test_bytes[i]);
            recv_and_check(test_bytes[i]);
        end

        if (b_frame_err || b_parity_err || b_overrun) begin
            $display("[FAIL] unexpected error flag(s): frame=%b parity=%b overrun=%b",
                      b_frame_err, b_parity_err, b_overrun);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("UART loopback test PASSED");
        else
            $display("UART loopback test FAILED with %0d error(s)", errors);

        $finish;
    end

    // Safety timeout in case the design hangs
    initial begin
        #2_000_000;
        $display("[FAIL] TIMEOUT - simulation did not complete");
        $finish;
    end

endmodule
