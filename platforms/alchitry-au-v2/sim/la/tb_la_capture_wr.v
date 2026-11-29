`timescale 1ns / 1ps
// Capture core + PR #18 PHY: fill both 4 KiB banks with TXE high (no WR),
// then TXE low must produce a 1024-word WR burst. Must not hang waiting
// on TXE/FULL to *start* the dump (live 0-byte IN / ReadPipeAsync).
module tb_la_capture_wr;
    reg         ft_clk = 1'b0;
    reg         rst = 1'b1;
    reg         ft_txe = 1'b1;
    wire [31:0] ft_data;
    wire [3:0]  ft_be;
    wire        ft_oe, ft_rd, ft_wr;
    wire        overflow_sticky, fifo_empty, tx_active;
    integer     wr_hold = 0;
    integer     wr_count = 0;
    integer     burst_pos = 0;
    integer     mid_bubbles = 0;
    integer     i;

    assign ft_data = 32'bz;
    assign ft_be   = 4'bz;

    la_capture_core u_core (
        .ft_clk          (ft_clk),
        .rst             (rst),
        .ft_data         (ft_data),
        .ft_be           (ft_be),
        .ft_rxf          (1'b1),
        .ft_txe          (ft_txe),
        .ft_oe           (ft_oe),
        .ft_rd           (ft_rd),
        .ft_wr           (ft_wr),
        .overflow_sticky (overflow_sticky),
        .fifo_empty      (fifo_empty),
        .tx_active       (tx_active),
        .source_sel      ()
    );

    always #5 ft_clk = ~ft_clk;

    always @(posedge ft_clk) begin
        if (!rst && ft_wr === 1'b0) begin
            wr_count = wr_count + 1;
            burst_pos = burst_pos + 1;
            if (burst_pos == 1024)
                burst_pos = 0;
        end else if (!rst && wr_count > 0 && burst_pos != 0 && burst_pos != 1024)
            mid_bubbles = mid_bubbles + 1;
    end

    initial begin
        repeat (8) @(posedge ft_clk);
        rst <= 1'b0;
        ft_txe <= 1'b1;
        for (i = 0; i < 5000; i = i + 1)
            @(posedge ft_clk);
        wr_hold = wr_count;
        if (wr_hold != 0)
            $display("FAIL WR while TXE high: wr_count=%0d", wr_hold);

        ft_txe <= 1'b0;
        for (i = 0; i < 8000; i = i + 1)
            @(posedge ft_clk);
        $display("tb_la_capture_wr wr_hold=%0d wr_count=%0d mid_bubbles=%0d tx_active=%0d ovf=%0d",
                 wr_hold, wr_count, mid_bubbles, tx_active, overflow_sticky);
        if (wr_hold != 0)
            $display("FAIL tb_la_capture_wr wrote while TXE held");
        else if (wr_count < 1024)
            $display("FAIL tb_la_capture_wr expected a 4 KiB WR burst after TXE low");
        else if (mid_bubbles != 0)
            $display("FAIL tb_la_capture_wr mid-burst WR bubbles=%0d", mid_bubbles);
        else
            $display("PASS tb_la_capture_wr");
        $finish;
    end
endmodule
