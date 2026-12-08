`timescale 1ns/1ps

module tb_line_buffer_5x5;
    localparam int DATA_W = 8;
    localparam int IMG_W  = 32;
    localparam int IMG_H  = 32;
    localparam int MAX_PIX = IMG_W * IMG_H;

    logic              clk;
    logic              rst_n;
    logic              valid_in;
    logic [DATA_W-1:0] pixel_in;
    logic [DATA_W-1:0] win_out [0:4][0:4];
    logic              window_valid;

    line_buffer_5x5 #(
        .DATA_W(DATA_W),
        .IMG_W(IMG_W)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .valid_in(valid_in),
        .pixel_in(pixel_in),
        .win_out(win_out),
        .window_valid(window_valid)
    );

    // 100 MHz clock (10 ns period)
    initial clk = 1'b0;
    always #5 clk = ~clk;

    logic [DATA_W-1:0] frame [0:IMG_H-1][0:IMG_W-1];

    int push_r [0:MAX_PIX-1];
    int push_c [0:MAX_PIX-1];
    int wr_ptr;
    int rd_ptr;
    int cur_r;
    int cur_c;

    int valid_win_cnt;
    int errors;
    int r;
    int c;
    int dr;
    int dc;
    int base_r;
    int base_c;

    initial begin
        errors        = 0;
        valid_win_cnt = 0;
        wr_ptr        = 0;
        rd_ptr        = 0;
        rst_n         = 1'b0;
        valid_in      = 1'b0;
        pixel_in      = '0;

        for (r = 0; r < IMG_H; r++) begin
            for (c = 0; c < IMG_W; c++) begin
                frame[r][c] = logic'(((r * 11 + c * 3 + 7) & 8'hFF));
            end
        end

        repeat (3) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;

        for (r = 0; r < IMG_H; r++) begin
            for (c = 0; c < IMG_W; c++) begin
                if (((r * IMG_W + c) % 19) == 0 && (r != 0 || c != 0)) begin
                    @(negedge clk);
                    valid_in = 1'b0;
                    pixel_in = 8'hEE;
                    @(posedge clk);
                    #1;
                    if (window_valid) begin
                        $display("[FAIL] t=%0t | window_valid asserted on bubble cycle", $time);
                        errors++;
                    end
                end

                @(negedge clk);
                valid_in = 1'b1;
                pixel_in = frame[r][c];
                push_r[wr_ptr] = r;
                push_c[wr_ptr] = c;
                wr_ptr++;

                @(posedge clk);
                #1;

                cur_r = push_r[rd_ptr];
                cur_c = push_c[rd_ptr];
                rd_ptr++;

                if (window_valid) begin
                    valid_win_cnt++;
                    base_r = cur_r - 4;
                    base_c = cur_c - 4;

                    if (base_r < 0 || base_r > (IMG_H - 5) || base_c < 0 || base_c > (IMG_W - 5)) begin
                        $display("[FAIL] t=%0t | window_valid out of bounds at (%0d,%0d)",
                                 $time, cur_r, cur_c);
                        errors++;
                    end else begin
                        for (dr = 0; dr < 5; dr++) begin
                            for (dc = 0; dc < 5; dc++) begin
                                if (win_out[dr][dc] !== frame[base_r + dr][base_c + dc]) begin
                                    $display("[FAIL] t=%0t | win[%0d][%0d] at (%0d,%0d): got=%0h exp=%0h",
                                             $time, dr, dc, base_r + dr, base_c + dc,
                                             win_out[dr][dc], frame[base_r + dr][base_c + dc]);
                                    errors++;
                                end
                            end
                        end
                    end
                end
            end
        end

        @(negedge clk);
        valid_in = 1'b0;
        pixel_in = '0;
        @(posedge clk);
        #1;

        if (valid_win_cnt !== 784) begin
            $display("[FAIL] Expected 784 valid 5x5 windows for 32x32 input, got %0d", valid_win_cnt);
            errors++;
        end

        if (errors == 0)
            $display("[PASS] Line buffer 5x5 verified across 32x32 frame (%0d valid windows)!", valid_win_cnt);
        else
            $display("[FAIL] Completed with %0d error(s).", errors);

        $finish;
    end

endmodule