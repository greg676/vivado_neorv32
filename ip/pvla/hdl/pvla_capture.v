`timescale 1ns / 1ps
// PVLA capture: all three packers live (4/8/16), mux by width, then
// 4 KiB ping-pong -> Lucid WR PHY. MMCM 400/200/100 clocks the nibble /
// byte / halfword shifters.
//
// C_PHY=0 FT601  — ft601_sync_fifo, TX_BURST_WORDS=1024, rx_ready=0
//                  C_PAD_MODE 0 = IOBUF 245 (default)  1 = ALWAYS_DRIVE
// C_PHY=1 STREAM — 32-bit AXI-Stream master
//
// One sample per samp_clk/C_SAMPLE_DIV. N samples fill one 32-bit USB word.
// Packed words land in cascaded FIFO36E1 FWFT banks (8 KiB).
// Dump starts at occupancy >= 1024 (14:31 live wrap). 15:48 then
// skip-4 in each 4 KiB tail — freeze packer + f0→f1 xfer while
// dumping so wrap holds the whole buffer. FT601 245 commits USB IN
// on 4 KiB. Independent-bank dump is not used. FIFO36 owns ADDRB:
// a fabric read pointer plus TXE was the live skip-4.
//
// Does not touch DDR3 / MIG / NeoRV32.
module pvla_capture #(
    parameter integer C_PHY             = 0,
    parameter integer C_HAS_AXI         = 0,
    parameter integer C_NUM_CH          = 8,
    parameter integer C_SAMPLE_MHZ      = 200,
    parameter integer C_SAMPLE_DIV      = 1,
    parameter integer C_SAMPLE_CLK_SRC  = 0,
    parameter integer C_INPUT_PATH      = 0,
    parameter integer C_PAD_MODE        = 0,
    parameter integer C_PRETRIG_SAMPLES = 4096,
    parameter integer C_DEFAULT_POST    = 2048,
    parameter [1:0]   C_DEFAULT_SOURCE  = 2'd0
) (
    input  wire                  cap_clk,
    input  wire                  cap_rst,
    input  wire                  samp_clk,
    input  wire                  samp_rst,
    input  wire                  clk100,
    input  wire                  clk200,
    input  wire                  clk400,
    input  wire                  mmcm_locked,

    input  wire [C_NUM_CH-1:0]   probe_i,

    input  wire                  cmd_valid,
    input  wire [31:0]           cmd_data,

    inout  wire [31:0]           ft_data,
    inout  wire [3:0]            ft_be,
    input  wire                  ft_rxf,
    input  wire                  ft_txe,
    output wire                  ft_oe,
    output wire                  ft_rd,
    output wire                  ft_wr,

    output wire [31:0]           m_axis_tdata,
    output wire                  m_axis_tvalid,
    input  wire                  m_axis_tready,
    output wire                  m_axis_tlast,

    output wire                  overflow_sticky,
    output wire                  fifo_empty,
    output wire                  fifo_full,
    output wire                  tx_active,
    output wire [1:0]            source_sel,
    output wire                  armed,
    output wire                  triggered,
    output wire                  cap_done,
    output wire [31:0]           overflow_cnt,
    output wire [31:0]           drop_cnt
);

    localparam integer BURST    = 1024;
    localparam [1:0]   SRC_CTR  = 2'd0;
    localparam [1:0]   SRC_WALK = 2'd1;
    localparam [1:0]   SRC_PROBE= 2'd2;
    localparam integer CMD_ARM  = 2;
    localparam integer CMD_TRIG = 3;
    localparam integer CMD_ABRT = 4;
    localparam integer DIV      = (C_SAMPLE_DIV < 1) ? 1 : C_SAMPLE_DIV;

    (* keep = "true" *) wire unused_cfg =
        (C_SAMPLE_MHZ != 0) ^ (C_PRETRIG_SAMPLES != 0) ^ (C_DEFAULT_POST != 0)
        ^ (C_SAMPLE_CLK_SRC != 0) ^ (C_PAD_MODE != 0) ^ (mmcm_locked != 0);

    // ── command / source (sample domain) ─────────────────────────
    // C_INPUT_PATH=1 (external) forces probe pins; never mix with pattern.
    reg [1:0]  source_r;
    reg        armed_r;
    reg        trig_r;
    reg        done_r;
    reg [C_NUM_CH-1:0] probe_d;
    wire       edge0 = probe_i[0] & ~probe_d[0];
    wire       auto_run = (C_HAS_AXI == 0);
    wire [1:0] src_eff = (C_INPUT_PATH != 0) ? SRC_PROBE : source_r;

    always @(posedge samp_clk) begin
        if (samp_rst) begin
            source_r <= C_DEFAULT_SOURCE;
            armed_r  <= auto_run;
            trig_r   <= 1'b0;
            done_r   <= 1'b0;
            probe_d  <= {C_NUM_CH{1'b0}};
        end else begin
            probe_d <= probe_i;
            if (cmd_valid) begin
                if (C_INPUT_PATH == 0)
                    source_r <= cmd_data[1:0];
                if (cmd_data[CMD_ABRT]) begin
                    armed_r <= 1'b0;
                    trig_r  <= 1'b0;
                    done_r  <= 1'b1;
                end else if (cmd_data[CMD_ARM]) begin
                    armed_r <= 1'b1;
                    trig_r  <= 1'b0;
                    done_r  <= 1'b0;
                end
                if (cmd_data[CMD_TRIG])
                    trig_r <= 1'b1;
            end else if (armed_r && !trig_r && (src_eff == SRC_PROBE) && edge0) begin
                trig_r <= 1'b1;
            end else if (auto_run) begin
                armed_r <= 1'b1;
            end
        end
    end

    assign source_sel = src_eff;
    assign armed      = armed_r;
    assign triggered  = trig_r || (src_eff != SRC_PROBE && armed_r);
    assign cap_done   = done_r;

    // ── sample strobe: samp_clk / C_SAMPLE_DIV ───────────────────
    reg [3:0] div_cnt;
    wire      div_tick = (DIV == 1) || (div_cnt == DIV[3:0] - 4'd1);

    always @(posedge samp_clk) begin
        if (samp_rst || !armed_r)
            div_cnt <= 4'd0;
        else if (div_tick)
            div_cnt <= 4'd0;
        else
            div_cnt <= div_cnt + 4'd1;
    end

    wire [C_NUM_CH-1:0] int_sample;
    wire                int_valid;
    wire                ext_ce = armed_r && div_tick;
    // Declared before u_src so the wrapping counter only ticks when the
    // active packer will take the sample (no skip-4 on USB backpressure).
    wire                pack4_ready, pack8_ready, pack16_ready;
    wire                pack_ready = (C_NUM_CH == 4)  ? pack4_ready :
                                     (C_NUM_CH == 16) ? pack16_ready :
                                                        pack8_ready;

    pvla_internal_src #(
        .C_NUM_CH (C_NUM_CH)
    ) u_src (
        .clk          (samp_clk),
        .rst          (samp_rst || !armed_r),
        .ce           (ext_ce && pack_ready && (C_INPUT_PATH == 0)
                       && (src_eff != SRC_PROBE)),
        .src          (src_eff),
        .probe_i      (probe_i),
        .sample_o     (int_sample),
        .sample_valid (int_valid)
    );

    // External / BD probe: register on the divider tick (LVCMOS33 pins or canvas).
    reg [C_NUM_CH-1:0] probe_r;
    reg                probe_v;
    always @(posedge samp_clk) begin
        if (samp_rst || !armed_r) begin
            probe_r <= {C_NUM_CH{1'b0}};
            probe_v <= 1'b0;
        end else begin
            probe_v <= 1'b0;
            if (ext_ce && ((C_INPUT_PATH != 0) || (src_eff == SRC_PROBE))) begin
                probe_r <= probe_i;
                probe_v <= 1'b1;
            end
        end
    end

    wire [C_NUM_CH-1:0] sample_w = (int_valid) ? int_sample : probe_r;
    wire                sample_v = int_valid | probe_v;

    // ── three packers always live; mux by C_NUM_CH ────────────────
    // All three share samp_clk (BUFGMUX 400/200/100 for 4/8/16) with the
    // source and FIFO write. A separate clk200 BUFG vs samp_clk BUFGMUX
    // was a 2:1 valid CDC — live host bytes skipped 38-3b / D2 stuck.
    (* keep = "true" *) wire unused_mmcm_clk = clk100 | clk200 | clk400;
    (* ASYNC_REG = "TRUE" *) reg [1:0] lock_s;
    always @(posedge samp_clk) lock_s <= {lock_s[0], mmcm_locked};
    wire pack_rst = samp_rst | ~lock_s[1];
    wire rst4  = pack_rst;
    wire rst8  = pack_rst;
    wire rst16 = pack_rst;

    wire [15:0] sample16;
    generate
        if (C_NUM_CH >= 16) begin : g_s16
            assign sample16 = sample_w;
        end else begin : g_spad
            assign sample16 = {{(16 - C_NUM_CH){1'b0}}, sample_w};
        end
    endgenerate

    wire        packed_ready;
    (* keep = "true" *) wire [31:0] pack4_word, pack8_word, pack16_word;
    wire        pack4_valid, pack8_valid, pack16_valid;

    (* DONT_TOUCH = "TRUE", keep_hierarchy = "yes" *)
    pvla_word_packer #(.C_NUM_CH(4)) u_pack4 (
        .clk          (samp_clk),
        .rst          (rst4),
        .arm          (armed_r && (C_NUM_CH == 4)),
        .sample_i     (sample16[3:0]),
        .sample_valid (sample_v),
        .sample_ready (pack4_ready),
        .word_o       (pack4_word),
        .word_valid   (pack4_valid),
        .word_ready   (packed_ready)
    );

    (* DONT_TOUCH = "TRUE", keep_hierarchy = "yes" *)
    pvla_word_packer #(.C_NUM_CH(8)) u_pack8 (
        .clk          (samp_clk),
        .rst          (rst8),
        .arm          (armed_r && (C_NUM_CH == 8)),
        .sample_i     (sample16[7:0]),
        .sample_valid (sample_v),
        .sample_ready (pack8_ready),
        .word_o       (pack8_word),
        .word_valid   (pack8_valid),
        .word_ready   (packed_ready)
    );

    (* DONT_TOUCH = "TRUE", keep_hierarchy = "yes" *)
    pvla_word_packer #(.C_NUM_CH(16)) u_pack16 (
        .clk          (samp_clk),
        .rst          (rst16),
        .arm          (armed_r && (C_NUM_CH == 16)),
        .sample_i     (sample16[15:0]),
        .sample_valid (sample_v),
        .sample_ready (pack16_ready),
        .word_o       (pack16_word),
        .word_valid   (pack16_valid),
        .word_ready   (packed_ready)
    );

    // Width case: one USB word from the selected packer. Others stay idle.
    // pack_ready is muxed above (gates the wrapping counter).
    reg [31:0] packed_word;
    reg        packed_valid;
    always @(*) begin
        case (C_NUM_CH)
            4: begin
                packed_word  = pack4_word;
                packed_valid = pack4_valid;
            end
            16: begin
                packed_word  = pack16_word;
                packed_valid = pack16_valid;
            end
            default: begin
                packed_word  = pack8_word;
                packed_valid = pack8_valid;
            end
        endcase
    end

    // ── 4 KiB ping-pong: cascaded FIFO36, dump at occ >= 1024 ──
    // Inferred dual-BRAM over-advanced ADDRB on TXE (live skip-4).
    // Independent-bank write-count dump (3eb4c17) → 0 USB samples.
    // 14:31 occupancy-cascade wrapped 00 01 02 03: start dump when
    // occupancy >= 1024, do not wait on EMPTY to *start*. 15:48 wrap
    // prefix then skip-4 tails (57→5c at byte 1656): freeze packer and
    // f0→f1 xfer while dumping so the dump bank is a frozen 4 KiB.
    wire        full0, empty0, full1, empty1;
    wire [31:0] fifo_mid;
    wire [31:0] tx_data;
    wire        tx_ready;
    reg         dumping;
    (* ASYNC_REG = "TRUE" *) reg [1:0] dump_s;
    (* ASYNC_REG = "TRUE" *) reg [1:0] empty0_c, full1_c;
    wire        dump_hold  = dump_s[1];
    wire        push       = packed_valid && !full0 && !dump_hold;
    wire        xfer       = !dump_hold && !empty0 && !full1;
    reg [9:0]   wr_n;
    reg [9:0]   beat;
    reg [1:0]   wr_fill_tog;
    reg [1:0]   rd_done_tog;
    (* ASYNC_REG = "TRUE" *) reg [1:0] fill_c1, fill_c2;
    wire        occ_ge_1024 = (fill_c2[0] != rd_done_tog[0]);
    wire        pop         = dumping && !empty1 && tx_ready;

    assign packed_ready = !full0 && !dump_hold;

    always @(posedge samp_clk) begin
        if (samp_rst)
            dump_s <= 2'b00;
        else
            dump_s <= {dump_s[0], dumping};
    end

    always @(posedge samp_clk) begin
        if (samp_rst) begin
            wr_n        <= 10'd0;
            wr_fill_tog <= 2'b00;
        end else if (push) begin
            if (wr_n == 10'd1023) begin
                wr_n           <= 10'd0;
                wr_fill_tog[0] <= ~wr_fill_tog[0];
            end else
                wr_n <= wr_n + 10'd1;
        end
    end

    la_fifo36_fwft u_f0 (
        .wr_clk (samp_clk),
        .rd_clk (samp_clk),
        .rst    (samp_rst),
        .din    (packed_word),
        .wr_en  (push),
        .full   (full0),
        .dout   (fifo_mid),
        .rd_en  (xfer),
        .empty  (empty0)
    );

    la_fifo36_fwft u_f1 (
        .wr_clk (samp_clk),
        .rd_clk (cap_clk),
        .rst    (cap_rst),
        .din    (fifo_mid),
        .wr_en  (xfer),
        .full   (full1),
        .dout   (tx_data),
        .rd_en  (pop),
        .empty  (empty1)
    );

    always @(posedge cap_clk) begin
        if (cap_rst) begin
            fill_c1     <= 2'b00;
            fill_c2     <= 2'b00;
            empty0_c    <= 2'b00;
            full1_c     <= 2'b00;
            dumping     <= 1'b0;
            beat        <= 10'd0;
            rd_done_tog <= 2'b00;
        end else begin
            fill_c1  <= wr_fill_tog;
            fill_c2  <= fill_c1;
            empty0_c <= {empty0_c[0], empty0};
            full1_c  <= {full1_c[0], full1};
            if (!dumping) begin
                beat <= 10'd0;
                // Occupancy >= 1024 (CDC of 1024 writes). Do not wait
                // on EMPTY to start — that was the 14:04 0-byte IN.
                // Hold until f1 is full (or f0 empty) so the dump bank
                // is a frozen 4 KiB (15:48 skip-4 tails).
                if (occ_ge_1024 && (empty0_c[1] || full1_c[1]))
                    dumping <= 1'b1;
            end else if (pop) begin
                if (beat == 10'd1023) begin
                    dumping        <= 1'b0;
                    rd_done_tog[0] <= ~rd_done_tog[0];
                    beat           <= 10'd0;
                end else
                    beat <= beat + 10'd1;
            end
        end
    end

    wire wr_full  = full0;
    wire tx_valid = dumping && !empty1;
    wire tx_last  = tx_valid && (beat == 10'd1023);

    // Overflow: a packed word arrived while the write bank was full.
    reg        ovf_r;
    reg [31:0] ovf_cnt_r;
    reg [31:0] drop_cnt_r;
    always @(posedge samp_clk) begin
        if (samp_rst) begin
            ovf_r      <= 1'b0;
            ovf_cnt_r  <= 32'd0;
            drop_cnt_r <= 32'd0;
        end else if (sample_v && !pack_ready && !dump_hold) begin
            ovf_r      <= 1'b1;
            ovf_cnt_r  <= ovf_cnt_r + 32'd1;
            drop_cnt_r <= drop_cnt_r + 32'd1;
        end
    end

    assign overflow_sticky = ovf_r;
    assign overflow_cnt    = ovf_cnt_r;
    assign drop_cnt        = drop_cnt_r;
    assign fifo_empty      = empty1 && empty0;
    assign fifo_full       = wr_full;

    // ── PHY / STREAM ─────────────────────────────────────────────
    wire [31:0] phy_rx_data;
    wire        phy_rx_valid;
    wire [3:0]  phy_rx_be;

    generate
        if (C_PHY == 0) begin : g_ft601
            ft601_sync_fifo #(
                .ALWAYS_DRIVE   (C_PAD_MODE),
                .TX_BURST_WORDS (BURST)
            ) u_phy (
                .ft_clk   (cap_clk),
                .rst      (cap_rst),
                .ft_data  (ft_data),
                .ft_be    (ft_be),
                .ft_rxf   (ft_rxf),
                .ft_txe   (ft_txe),
                .ft_oe    (ft_oe),
                .ft_rd    (ft_rd),
                .ft_wr    (ft_wr),
                .rx_data  (phy_rx_data),
                .rx_be    (phy_rx_be),
                .rx_valid (phy_rx_valid),
                .rx_ready (1'b0),
                .tx_data  (tx_data),
                .tx_be    (4'hF),
                .tx_valid (tx_valid),
                .tx_ready (tx_ready)
            );

            assign m_axis_tdata  = 32'h0;
            assign m_axis_tvalid = 1'b0;
            assign m_axis_tlast  = 1'b0;
            assign tx_active     = dumping;
        end else begin : g_stream
            assign phy_rx_data  = 32'h0;
            assign phy_rx_be    = 4'h0;
            assign phy_rx_valid = 1'b0;

            assign ft_data = 32'bz;
            assign ft_be   = 4'bz;
            assign ft_oe   = 1'b1;
            assign ft_rd   = 1'b1;
            assign ft_wr   = 1'b1;

            assign tx_ready      = m_axis_tready;
            assign m_axis_tdata  = tx_data;
            assign m_axis_tvalid = tx_valid;
            assign m_axis_tlast  = tx_last;
            assign tx_active     = tx_valid && tx_ready;
        end
    endgenerate

    (* keep = "true" *) wire [31:0] packed_keep    = packed_word;
    (* keep = "true" *) wire [31:0] rx_data_keep   = phy_rx_data;
    (* keep = "true" *) wire [3:0]  rx_be_keep     = phy_rx_be;
    (* keep = "true" *) wire        rx_valid_keep  = phy_rx_valid;

endmodule
