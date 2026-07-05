// uart_tx.v
//
// UART transmitter. Sends LSB first: start bit, DATA_BITS data bits,
// an optional parity bit, then STOP_BITS stop bits. Bit timing is
// derived from the 16x-oversampled `s_tick` produced by uart_baud_gen.
//
// Pulse tx_start for one clock while tx_busy is low to load tx_data and
// begin a frame. tx_done_tick pulses for one clock when the stop bit(s)
// complete.

module uart_tx #(
    parameter integer DATA_BITS   = 8,
    parameter integer STOP_BITS   = 1,  // 1 or 2
    parameter integer PARITY_MODE = 0   // 0 = none, 1 = even, 2 = odd
) (
    input  wire                  clk,
    input  wire                  rst_n,
    input  wire                  s_tick,
    input  wire                  tx_start,
    input  wire [DATA_BITS-1:0]  tx_data,
    output reg                   tx_busy,
    output reg                   tx_done_tick,
    output reg                   tx
);

    localparam integer IDX_W = (DATA_BITS <= 1) ? 1 : $clog2(DATA_BITS);

    localparam [2:0] ST_IDLE   = 3'd0,
                     ST_START  = 3'd1,
                     ST_DATA   = 3'd2,
                     ST_PARITY = 3'd3,
                     ST_STOP   = 3'd4;

    reg [2:0]           state;
    reg [3:0]           tick_cnt;
    reg [IDX_W-1:0]      bit_idx;
    reg [DATA_BITS-1:0]  shift_reg;
    reg                  parity_bit;
    reg [1:0]            stop_cnt;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state        <= ST_IDLE;
            tick_cnt     <= 4'd0;
            bit_idx      <= {IDX_W{1'b0}};
            shift_reg    <= {DATA_BITS{1'b0}};
            parity_bit   <= 1'b0;
            stop_cnt     <= 2'd0;
            tx           <= 1'b1;
            tx_busy      <= 1'b0;
            tx_done_tick <= 1'b0;
        end else begin
            tx_done_tick <= 1'b0;

            case (state)
                ST_IDLE: begin
                    tx      <= 1'b1;
                    tx_busy <= 1'b0;
                    if (tx_start) begin
                        state      <= ST_START;
                        tick_cnt   <= 4'd0;
                        shift_reg  <= tx_data;
                        parity_bit <= 1'b0;
                        tx_busy    <= 1'b1;
                    end
                end

                ST_START: begin
                    tx <= 1'b0;
                    if (s_tick) begin
                        if (tick_cnt == 4'd15) begin
                            tick_cnt <= 4'd0;
                            bit_idx  <= {IDX_W{1'b0}};
                            state    <= ST_DATA;
                        end else begin
                            tick_cnt <= tick_cnt + 4'd1;
                        end
                    end
                end

                ST_DATA: begin
                    tx <= shift_reg[0];
                    if (s_tick) begin
                        if (tick_cnt == 4'd15) begin
                            tick_cnt   <= 4'd0;
                            shift_reg  <= shift_reg >> 1;
                            parity_bit <= parity_bit ^ shift_reg[0];
                            if (bit_idx == DATA_BITS - 1) begin
                                if (PARITY_MODE != 0) begin
                                    state <= ST_PARITY;
                                end else begin
                                    state    <= ST_STOP;
                                    stop_cnt <= 2'd0;
                                end
                            end else begin
                                bit_idx <= bit_idx + 1'b1;
                            end
                        end else begin
                            tick_cnt <= tick_cnt + 4'd1;
                        end
                    end
                end

                ST_PARITY: begin
                    tx <= (PARITY_MODE == 2) ? ~parity_bit : parity_bit;
                    if (s_tick) begin
                        if (tick_cnt == 4'd15) begin
                            tick_cnt <= 4'd0;
                            state    <= ST_STOP;
                            stop_cnt <= 2'd0;
                        end else begin
                            tick_cnt <= tick_cnt + 4'd1;
                        end
                    end
                end

                ST_STOP: begin
                    tx <= 1'b1;
                    if (s_tick) begin
                        if (tick_cnt == 4'd15) begin
                            tick_cnt <= 4'd0;
                            if (stop_cnt == STOP_BITS - 1) begin
                                state        <= ST_IDLE;
                                tx_busy      <= 1'b0;
                                tx_done_tick <= 1'b1;
                            end else begin
                                stop_cnt <= stop_cnt + 1'b1;
                            end
                        end else begin
                            tick_cnt <= tick_cnt + 4'd1;
                        end
                    end
                end

                default: state <= ST_IDLE;
            endcase
        end
    end

endmodule
