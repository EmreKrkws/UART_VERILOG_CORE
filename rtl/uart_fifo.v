// uart_fifo.v
//
// Small synchronous FIFO used to buffer bytes between the UART core and
// the host logic so the host does not have to service every byte at
// wire speed. First-word-fall-through: rd_data always shows the next
// item to be read; pulse rd_en for one clock to pop it.

module uart_fifo #(
    parameter integer DATA_WIDTH = 8,
    parameter integer FIFO_DEPTH = 16  // must be a power of two
) (
    input  wire                   clk,
    input  wire                   rst_n,

    input  wire                   wr_en,
    input  wire [DATA_WIDTH-1:0]  wr_data,

    input  wire                   rd_en,
    output wire [DATA_WIDTH-1:0]  rd_data,

    output wire                   full,
    output wire                   empty
);

    localparam integer ADDR_W = $clog2(FIFO_DEPTH);

    reg [DATA_WIDTH-1:0] mem [0:FIFO_DEPTH-1];
    reg [ADDR_W:0]       wr_ptr;
    reg [ADDR_W:0]       rd_ptr;

    wire wr_allow = wr_en && !full;
    wire rd_allow = rd_en && !empty;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_ptr <= {(ADDR_W + 1) {1'b0}};
        end else if (wr_allow) begin
            mem[wr_ptr[ADDR_W-1:0]] <= wr_data;
            wr_ptr                  <= wr_ptr + 1'b1;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rd_ptr <= {(ADDR_W + 1) {1'b0}};
        end else if (rd_allow) begin
            rd_ptr <= rd_ptr + 1'b1;
        end
    end

    assign rd_data = mem[rd_ptr[ADDR_W-1:0]];
    assign empty   = (wr_ptr == rd_ptr);
    assign full    = (wr_ptr[ADDR_W-1:0] == rd_ptr[ADDR_W-1:0]) &&
                      (wr_ptr[ADDR_W]    != rd_ptr[ADDR_W]);

endmodule
