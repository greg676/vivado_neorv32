`timescale 1ns / 1ps
// Stream packed 8-bit LA samples through two 4 KiB FIFO36 banks, then the
// PR #18 FT601 PHY. NEVER RD: host IN only. ALWAYS_DRIVE so the 4 KiB
// write bursts stay on the proven TX_ONLY pad path (OBUF, Lucid
// DATA-before-WR). WR deasserts when TXE (PHY can_wr).
//
// 8 ch / 200 MS/s = 50 Mword/s USB: one packed word every 2 ft_clk when
// the ping-pong has room. Sampler enable is wr_ready && rate_div, not
// PHY tx_ready / TXE. FIFO36 owns ADDRB so TXE only pops the dump word.
module la_capture_core #(
    parameter [1:0] SOURCE = 2'd0
) (
    input  wire        ft_clk,
    input  wire        rst,

    inout  wire [31:0] ft_data,
    inout  wire [3:0]  ft_be,
    input  wire        ft_rxf,
    input  wire        ft_txe,
    output wire        ft_oe,
    output wire        ft_rd,
    output wire        ft_wr,

    output wire        overflow_sticky,
    output wire        fifo_empty,
    output wire        tx_active,
    output wire [1:0]  source_sel
);

    wire [7:0]  s0, s1, s2, s3;
    wire [31:0] samp_word;
    wire        wr_ready;
    wire [31:0] pp_data;
    wire        pp_valid;
    wire        phy_ready;
    wire        dump_active;
    wire [31:0] rx_data;
    wire [3:0]  rx_be;
    wire        rx_valid;

    // 100 MHz ft_clk, one 32-bit word every 2 clocks = 50 Mword/s =
    // 200 MS/s at 4 samples/word. Freeze the divider when the FIFO is
    // full so a later wr_ready does not glitch two enables in a row.
    reg rate_div;
    always @(posedge ft_clk) begin
        if (rst)
            rate_div <= 1'b0;
        else if (wr_ready)
            rate_div <= ~rate_div;
    end

    wire pat_en = wr_ready && rate_div;

    // 14:51 wrap: start dump when queued >= 1024. xfer always fills f1.
    // 04806aa filled[rd_bank] && pp_valid → 0 USB. Do not pause packer.
    reg         dumping;
    reg [11:0]  queued;
    reg [9:0]   beat;

    wire push     = pat_en && wr_ready;
    wire pop      = dumping && pp_valid && phy_ready;
    wire tx_valid = dumping && pp_valid;

    always @(posedge ft_clk) begin
        if (rst) begin
            dumping <= 1'b0;
            queued  <= 12'd0;
            beat    <= 10'd0;
        end else begin
            case ({push, pop})
                2'b10: queued <= queued + 12'd1;
                2'b01: queued <= queued - 12'd1;
                default: ;
            endcase
            if (!dumping) begin
                beat <= 10'd0;
                if (queued >= 12'd1024)
                    dumping <= 1'b1;
            end else if (pop) begin
                if (beat == 10'd1023) begin
                    beat <= 10'd0;
                    if (queued < 12'd1024)
                        dumping <= 1'b0;
                end else
                    beat <= beat + 10'd1;
            end
        end
    end

    assign source_sel = SOURCE;
    assign samp_word  = {s3, s2, s1, s0};
    assign fifo_empty = ~pp_valid;
    assign tx_active  = dump_active || dumping;

    la_pattern #(
        .SOURCE (SOURCE)
    ) u_pat (
        .clk    (ft_clk),
        .rst    (rst),
        .enable (pat_en),
        .s0     (s0),
        .s1     (s1),
        .s2     (s2),
        .s3     (s3)
    );

    la_pingpong_bram #(
        .WORDS (1024)
    ) u_pp (
        .clk             (ft_clk),
        .rst             (rst),
        .wr_data         (samp_word),
        .wr_valid        (pat_en),
        .wr_ready        (wr_ready),
        .tx_data         (pp_data),
        .tx_valid        (pp_valid),
        .tx_last         (),
        .tx_ready        (dumping && phy_ready),
        .overflow_sticky (overflow_sticky),
        .dump_active     (dump_active),
        .banks_full      ()
    );

    ft601_sync_fifo #(
        .ALWAYS_DRIVE   (1),
        .TX_BURST_WORDS (1024)
    ) u_phy (
        .ft_clk   (ft_clk),
        .rst      (rst),
        .ft_data  (ft_data),
        .ft_be    (ft_be),
        .ft_rxf   (ft_rxf),
        .ft_txe   (ft_txe),
        .ft_oe    (ft_oe),
        .ft_rd    (ft_rd),
        .ft_wr    (ft_wr),
        .rx_data  (rx_data),
        .rx_be    (rx_be),
        .rx_valid (rx_valid),
        .rx_ready (1'b0),
        .tx_data  (pp_data),
        .tx_be    (4'hF),
        .tx_valid (tx_valid),
        .tx_ready (phy_ready)
    );

    (* keep = "true" *) wire [31:0] rx_data_keep  = rx_data;
    (* keep = "true" *) wire [3:0]  rx_be_keep    = rx_be;
    (* keep = "true" *) wire        rx_valid_keep = rx_valid;

endmodule
