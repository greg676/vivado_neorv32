`timescale 1ns / 1ps
// Circular pre-trigger buffer. Depth is C_PRETRIG_BRAM * 1024 packed
// USB words (one RAMB36E1 as 1024x32 each). Ping-pong 4 KiB PHY FIFO
// stays two RAMB36 and is not this memory.
//
// Writes wrap while armed. Read port follows the last write so synth
// keeps the BRAMs (dump-on-lock comes later). No DDR3. No NeoRV32.
module pvla_pretrig_bram #(
    parameter integer C_PRETRIG_BRAM = 16
) (
    input  wire        clk,
    input  wire        rst,
    input  wire        we,
    input  wire [31:0] wdata,
    output reg  [31:0] last_q,
    output reg  [15:0] wr_index
);
    localparam integer DEPTH = C_PRETRIG_BRAM * 1024;
    localparam integer AW    = (DEPTH <= 2) ? 1 : $clog2(DEPTH);

    (* ram_style = "block" *) reg [31:0] mem [0:DEPTH-1];

    reg [AW-1:0] wr;
    reg [AW-1:0] rd;

    wire [AW-1:0] wr_nxt = (wr == DEPTH[AW-1:0] - 1'b1) ?
        {AW{1'b0}} : (wr + 1'b1);

    always @(posedge clk) begin
        if (we)
            mem[wr] <= wdata;
        last_q <= mem[rd];
    end

    always @(posedge clk) begin
        if (rst) begin
            wr       <= {AW{1'b0}};
            rd       <= {AW{1'b0}};
            wr_index <= 16'd0;
        end else if (we) begin
            rd       <= wr;
            wr       <= wr_nxt;
            wr_index <= wr_nxt;
        end
    end
endmodule
