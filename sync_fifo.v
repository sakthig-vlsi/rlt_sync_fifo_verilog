module sync_fifo #(
    parameter DATA_WIDTH = 8,
    parameter DEPTH      = 16,
    parameter ADDR_WIDTH = $clog2(DEPTH)
)(
    input  wire                  clk,
    input  wire                  rst_n,     // Active-low synchronous reset
    input  wire                  wr_en,     // Write request
    input  wire [DATA_WIDTH-1:0] wr_data,   // Write data bus
    input  wire                  rd_en,     // Read request
    output reg  [DATA_WIDTH-1:0] rd_data,   // Read data bus
    output wire                  full,      // FIFO full flag
    output wire                  empty,     // FIFO empty flag
    output wire                  almost_full,
    output wire                  almost_empty,
    output reg  [ADDR_WIDTH:0]   count      // Number of stored elements (0 to DEPTH)
);

    // Memory array
    reg [DATA_WIDTH-1:0] mem [0:DEPTH-1];

    // Read and write pointers with extra MSB to distinguish full vs. empty
    reg [ADDR_WIDTH:0] wr_ptr;
    reg [ADDR_WIDTH:0] rd_ptr;

    wire [ADDR_WIDTH-1:0] wr_addr = wr_ptr[ADDR_WIDTH-1:0];
    wire [ADDR_WIDTH-1:0] rd_addr = rd_ptr[ADDR_WIDTH-1:0];

    // Qualify write and read operations against full/empty status
    wire do_write = wr_en && !full;
    wire do_read  = rd_en && !empty;

    // Full when MSBs differ and lower address bits match; Empty when pointers match
    assign full  = (wr_ptr[ADDR_WIDTH] != rd_ptr[ADDR_WIDTH]) && (wr_addr == rd_addr);
    assign empty = (wr_ptr == rd_ptr);

    // Optional watermark flags
    assign almost_full  = (count >= (DEPTH - 1));
    assign almost_empty = (count <= 1);

    // Write pointer and memory update
    always @(posedge clk) begin
        if (!rst_n) begin
            wr_ptr <= {(ADDR_WIDTH+1){1'b0}};
        end else if (do_write) begin
            mem[wr_addr] <= wr_data;
            wr_ptr       <= wr_ptr + 1'b1;
        end
    end

    // Read pointer and registered read data update
    always @(posedge clk) begin
        if (!rst_n) begin
            rd_ptr  <= {(ADDR_WIDTH+1){1'b0}};
            rd_data <= {DATA_WIDTH{1'b0}};
        end else if (do_read) begin
            rd_data <= mem[rd_addr];
            rd_ptr  <= rd_ptr + 1'b1;
        end
    end

    // Element counter logic (handles simultaneous read & write cleanly)
    always @(posedge clk) begin
        if (!rst_n) begin
            count <= {(ADDR_WIDTH+1){1'b0}};
        end else begin
            case ({do_write, do_read})
                2'b10:   count <= count + 1'b1; // Write only
                2'b01:   count <= count - 1'b1; // Read only
                2'b11:   count <= count;        // Simultaneous read & write
                default: count <= count;        // Idle
            endcase
        end
    end

endmodule
