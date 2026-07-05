// uart_baud_gen.v
//
// Generates a single-cycle "tick" pulse at OVERSAMPLE times the requested
// baud rate. uart_tx.v and uart_rx.v both consume this tick and count 16
// of them per bit period, which is the standard way to keep a UART's
// sampling point away from the bit edges.

module uart_baud_gen #(
    parameter integer CLK_FREQ_HZ = 50_000_000,
    parameter integer BAUD_RATE   = 115200,
    parameter integer OVERSAMPLE  = 16
) (
    input  wire clk,
    input  wire rst_n,
    output reg  tick
);

    localparam integer DIVISOR = (CLK_FREQ_HZ / (BAUD_RATE * OVERSAMPLE)) < 1
                               ? 1
                               : (CLK_FREQ_HZ / (BAUD_RATE * OVERSAMPLE));

    localparam integer CNT_W = (DIVISOR <= 1) ? 1 : $clog2(DIVISOR);

    reg [CNT_W-1:0] count;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            count <= {CNT_W{1'b0}};
            tick  <= 1'b0;
        end else if (count == DIVISOR[CNT_W-1:0] - 1'b1) begin
            count <= {CNT_W{1'b0}};
            tick  <= 1'b1;
        end else begin
            count <= count + 1'b1;
            tick  <= 1'b0;
        end
    end

endmodule
