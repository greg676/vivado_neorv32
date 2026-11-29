`timescale 1ns / 1ps
// Two 4 KiB FIFO36 banks cascaded as one 8 KiB FWFT in front of the
// PR #18 PHY. Sampler enable is wr_ready (occupancy), never TXE.
//
// Live 14:31 / 15:48: occupancy >= 1024 starts dump (independent-bank
// write-count 3eb4c17 / 14:41 → 0 USB). 15:48 then skip-4 in each 4 KiB
// tail (57→5c at byte 1656, then +5 every 4) because fill kept running
// at 50 Mword/s while dump popped at 100 MHz. Freeze the source and the
// f0→f1 xfer for the 1024-word dump so wrap holds for the whole buffer.
// Start dump when the dump bank is full (or total occ>=1024 and f0 empty)
// so f1 holds a frozen 4 KiB. TXE only pops.
//
// Synth: two FIFO36E1 FWFT cascaded (1024x32). Icarus: behavioral
// dual-BRAM with the same occupancy dump. ADDRB lives in the FIFO.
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

    localparam integer DEPTH = WORDS * 2;

    wire [11:0] occ;
    wire        has_word;
    wire        dump_arm;
    reg         dumping;
    reg [9:0]   beat;

    wire pop = dumping && has_word && tx_ready;

    assign tx_valid    = dumping && has_word;
    assign tx_last     = tx_valid && (beat == 10'd1023);
    assign dump_active = dumping;
    assign banks_full  = {occ >= WORDS[11:0], occ == DEPTH[11:0]};

    always @(posedge clk) begin
        if (rst) begin
            dumping <= 1'b0;
            beat    <= 10'd0;
        end else if (!dumping) begin
            beat <= 10'd0;
            // Frozen 4 KiB in the dump bank — not EMPTY-to-start (14:04
            // 0 USB), not write-count on independent banks (3eb4c17).
            if (dump_arm)
                dumping <= 1'b1;
        end else if (pop) begin
            if (beat == 10'd1023) begin
                beat     <= 10'd0;
                dumping  <= 1'b0;
            end else
                beat <= beat + 10'd1;
        end
    end

`ifdef ICARUS
    (* ram_style = "block" *) reg [31:0] bank0 [0:WORDS-1];
    (* ram_style = "block" *) reg [31:0] bank1 [0:WORDS-1];

    reg [10:0] wa;
    reg [10:0] ra;
    reg [11:0] used;
    reg [11:0] mem_used;
    reg        s1_v, s2_v;
    reg [31:0] s1, s2;
    reg [31:0] rd0, rd1;
    reg        rsel;
    reg        issue_d;

    wire        push     = wr_valid && wr_ready;
    wire        take2    = !s2_v || pop;
    wire        s1_room  = ((!s1_v && !issue_d) || take2);
    wire        issue    = (mem_used != 12'd0) && s1_room;
    wire        s1_load  = issue_d && (!take2 || s1_v);
    wire        s2_from1 = take2 && s1_v;
    wire        s2_bypass= take2 && !s1_v && issue_d;
    wire [31:0] ram_q    = rsel ? rd1 : rd0;

    assign dump_arm = (occ >= WORDS[11:0]);
    assign wr_ready = (used < WORDS[11:0]) && !dumping;
    assign occ      = used;
    assign has_word = s2_v;
    assign tx_data  = s2;

    always @(posedge clk) begin
        if (push && (wa[10] == 1'b0))
            bank0[wa[9:0]] <= wr_data;
        rd0 <= bank0[ra[9:0]];
    end

    always @(posedge clk) begin
        if (push && (wa[10] == 1'b1))
            bank1[wa[9:0]] <= wr_data;
        rd1 <= bank1[ra[9:0]];
    end

    always @(posedge clk) begin
        if (rst) begin
            wa              <= 11'd0;
            ra              <= 11'd0;
            used            <= 12'd0;
            mem_used        <= 12'd0;
            s1_v            <= 1'b0;
            s2_v            <= 1'b0;
            s1              <= 32'd0;
            s2              <= 32'd0;
            rsel            <= 1'b0;
            issue_d         <= 1'b0;
            overflow_sticky <= 1'b0;
        end else begin
            if (wr_valid && (used == DEPTH[11:0]))
                overflow_sticky <= 1'b1;

            if (push)
                wa <= wa + 11'd1;

            case ({push, pop})
                2'b10: used <= used + 12'd1;
                2'b01: used <= used - 12'd1;
                default: ;
            endcase

            if (push && !issue)
                mem_used <= mem_used + 12'd1;
            else if (!push && issue && (mem_used != 12'd0))
                mem_used <= mem_used - 12'd1;

            rsel    <= ra[10];
            issue_d <= issue;
            if (issue && (mem_used != 12'd0))
                ra <= ra + 11'd1;

            if (s1_load)
                s1 <= ram_q;

            if (s2_from1) begin
                s2   <= s1;
                s2_v <= 1'b1;
            end else if (s2_bypass) begin
                s2   <= ram_q;
                s2_v <= 1'b1;
            end else if (take2) begin
                s2_v <= 1'b0;
            end

            if (s1_load)
                s1_v <= 1'b1;
            else if (take2)
                s1_v <= 1'b0;
        end
    end
`else
    wire        full0, empty0, full1, empty1;
    wire [31:0] mid;
    wire        push = wr_valid && !full0 && !dumping;
    // Freeze the cascade during dump (15:48 skip-4: xfer+pop on FIFO36
    // FWFT dropped a stored word every USB beat in each 4 KiB tail).
    wire        xfer = !dumping && !empty0 && !full1;
    reg [11:0]  occ_r;

    assign dump_arm = full1 || ((occ >= WORDS[11:0]) && empty0);
    assign wr_ready = !full0 && !dumping && !dump_arm;
    assign occ      = occ_r;
    assign has_word = !empty1;

    la_fifo36_fwft u_f0 (
        .wr_clk (clk),
        .rd_clk (clk),
        .rst    (rst),
        .din    (wr_data),
        .wr_en  (push),
        .full   (full0),
        .dout   (mid),
        .rd_en  (xfer),
        .empty  (empty0)
    );

    la_fifo36_fwft u_f1 (
        .wr_clk (clk),
        .rd_clk (clk),
        .rst    (rst),
        .din    (mid),
        .wr_en  (xfer),
        .full   (full1),
        .dout   (tx_data),
        .rd_en  (pop),
        .empty  (empty1)
    );

    always @(posedge clk) begin
        if (rst) begin
            overflow_sticky <= 1'b0;
            occ_r           <= 12'd0;
        end else begin
            if (wr_valid && full0 && !dumping)
                overflow_sticky <= 1'b1;
            case ({push, pop})
                2'b10: occ_r <= occ_r + 12'd1;
                2'b01: occ_r <= occ_r - 12'd1;
                default: ;
            endcase
        end
    end
`endif

endmodule
