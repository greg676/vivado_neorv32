`timescale 1ns / 1ps
// Two independent 4 KiB FIFO36 banks (not a cascaded 8 KiB FWFT).
// Fill bank A to 1024 (write count, never FULL/TXE), then dump A at
// 1 word/ft_clk with WR held while filling B. Silicon note from #22:
// tx_valid=dump_q gated on full[sel] NBA → 0-byte IN. Do not wait on
// TXE or FULL to *start* a dump. TXE only pops (rd_en).
//
// Sampler wr_ready is occupancy of the write bank, never PHY TXE.
module la_pingpong_bram #(
    parameter integer WORDS = 1024
) (
    input  wire        clk,
    input  wire        rst,

    input  wire [31:0] wr_data,
    input  wire        wr_valid,
    output wire        wr_ready,

    output wire [31:0] tx_data,
    output wire        tx_valid,
    output wire        tx_last,
    input  wire        tx_ready,

    output reg         overflow_sticky,
    output wire        dump_active,
    output wire [1:0]  banks_full
);

    reg        wr_bank;
    reg        rd_bank;
    reg [9:0]  wr_n;
    reg [9:0]  beat;
    reg [1:0]  filled;

    wire        full0, full1, empty0, empty1;
    wire [31:0] dout0, dout1;

    wire wr_full  = wr_bank ? full1  : full0;
    wire rd_empty = rd_bank ? empty1 : empty0;

    assign wr_ready    = !filled[wr_bank] && !wr_full;
    assign tx_valid    = filled[rd_bank] && !rd_empty;
    assign tx_data     = rd_bank ? dout1 : dout0;
    assign tx_last     = tx_valid && (beat == 10'd1023);
    assign dump_active = filled[rd_bank];
    assign banks_full  = filled;

    wire push = wr_valid && wr_ready;
    wire pop  = tx_valid && tx_ready;

    la_fifo36_fwft u_b0 (
        .wr_clk (clk),
        .rd_clk (clk),
        .rst    (rst),
        .din    (wr_data),
        .wr_en  (push && (wr_bank == 1'b0)),
        .full   (full0),
        .dout   (dout0),
        .rd_en  (pop && (rd_bank == 1'b0)),
        .empty  (empty0)
    );

    la_fifo36_fwft u_b1 (
        .wr_clk (clk),
        .rd_clk (clk),
        .rst    (rst),
        .din    (wr_data),
        .wr_en  (push && (wr_bank == 1'b1)),
        .full   (full1),
        .dout   (dout1),
        .rd_en  (pop && (rd_bank == 1'b1)),
        .empty  (empty1)
    );

    always @(posedge clk) begin
        if (rst) begin
            wr_bank         <= 1'b0;
            rd_bank         <= 1'b0;
            wr_n            <= 10'd0;
            beat            <= 10'd0;
            filled          <= 2'b00;
            overflow_sticky <= 1'b0;
        end else begin
            // 1-cycle dump latency at 1:1 fill can refuse a write while
            // the other bank is still popping — not a stuck overflow.
            if (wr_valid && !wr_ready && !pop)
                overflow_sticky <= 1'b1;

            if (push) begin
                if (wr_n == 10'd1023) begin
                    wr_n            <= 10'd0;
                    filled[wr_bank] <= 1'b1;
                    wr_bank         <= ~wr_bank;
                end else
                    wr_n <= wr_n + 10'd1;
            end

            if (pop) begin
                if (beat == 10'd1023) begin
                    beat            <= 10'd0;
                    filled[rd_bank] <= 1'b0;
                    rd_bank         <= ~rd_bank;
                end else
                    beat <= beat + 10'd1;
            end
        end
    end

endmodule
