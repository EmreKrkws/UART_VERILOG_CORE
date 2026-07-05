// uart_rx.v
//
// UART receiver. Detects the start bit, re-checks it at mid-bit to reject
// glitches, then samples DATA_BITS data bits, an optional parity bit and
// STOP_BITS stop bits, all at the bit centre using the 16x-oversampled
// `s_tick` from uart_baud_gen. `rx` must already be synchronized to `clk`
// (uart_top.v provides a 2-flop synchronizer for the external pin).
//
// rx_done_tick pulses for one clock with rx_data valid. frame_error and
// parity_error are valid on the same cycle as rx_done_tick.

module uart_rx #(
    parameter integer DATA_BITS   = 8,
    parameter integer STOP_BITS   = 1,  // 1 or 2
    parameter integer PARITY_MODE = 0   // 0 = none, 1 = even, 2 = odd
) (
    input  wire                  clk,
    input  wire                  rst_n,
    input  wire                  s_tick,
    input  wire                  rx,
    output reg  [DATA_BITS-1:0]  rx_data,
    output reg                   rx_done_tick,
    output reg                   frame_error,
    output reg                   parity_error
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
    reg                  parity_calc;
    reg [1:0]            stop_cnt;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state        <= ST_IDLE;
            tick_cnt     <= 4'd0;
            bit_idx      <= {IDX_W{1'b0}};
            shift_reg    <= {DATA_BITS{1'b0}};
            parity_calc  <= 1'b0;
            stop_cnt     <= 2'd0;
            rx_data      <= {DATA_BITS{1'b0}};
            rx_done_tick <= 1'b0;
            frame_error  <= 1'b0;
            parity_error <= 1'b0;
        end else begin
            rx_done_tick <= 1'b0;

            case (state)
                ST_IDLE: begin
                    if (!rx) begin
                        state    <= ST_START;
                        tick_cnt <= 4'd0;
                    end
                end

                ST_START: begin
                    if (s_tick) begin
                        if (tick_cnt == 4'd7) begin
                            if (!rx) begin
                                tick_cnt    <= 4'd0;
                                bit_idx     <= {IDX_W{1'b0}};
                                parity_calc <= 1'b0;
                                state       <= ST_DATA;
                            end else begin
                                state <= ST_IDLE; // glitch, not a real start bit
                            end
                        end else begin
                            tick_cnt <= tick_cnt + 4'd1;
                        end
                    end
                end

                ST_DATA: begin
                    if (s_tick) begin
                        if (tick_cnt == 4'd15) begin
                            tick_cnt    <= 4'd0;
                            shift_reg   <= {rx, shift_reg[DATA_BITS-1:1]};
                            parity_calc <= parity_calc ^ rx;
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
                    if (s_tick) begin
                        if (tick_cnt == 4'd15) begin
                            tick_cnt     <= 4'd0;
                            parity_error <= (rx != ((PARITY_MODE == 2) ? ~parity_calc : parity_calc));
                            state        <= ST_STOP;
                            stop_cnt     <= 2'd0;
                        end else begin
                            tick_cnt <= tick_cnt + 4'd1;
                        end
                    end
                end

                ST_STOP: begin
                    if (s_tick) begin
                        if (tick_cnt == 4'd15) begin
                            tick_cnt <= 4'd0;
                            if (stop_cnt == STOP_BITS - 1) begin
                                state        <= ST_IDLE;
                                rx_data      <= shift_reg;
                                rx_done_tick <= 1'b1;
                                frame_error  <= ~rx; // stop bit must be '1'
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
