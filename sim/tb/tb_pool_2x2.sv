`timescale 1ns/1ps

module tb_pool_2x2;
    localparam int DATA_W = 8;
    localparam int IMG_W  = 28;
    localparam int IMG_H  = 28;
    localparam int OUT_W  = IMG_W / 2;
    localparam int OUT_H  = IMG_H / 2;

    logic              clk;
    logic              rst_n;
    logic              valid_in;
    logic [DATA_W-1:0] pixel_in;
    logic [DATA_W-1:0] pixel_out;
    logic              valid_out;

    pool_2x2 #(
        .DATA_W(DATA_W),
        .IMG_W(IMG_W),
        .IMG_H(IMG_H)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .valid_in(valid_in),
        .pixel_in(pixel_in),
        .pixel_out(pixel_out),
        .valid_out(valid_out)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    logic [DATA_W-1:0] grid [0:IMG_H-1][0:IMG_W-1];
    logic [DATA_W-1:0] exp_map [0:OUT_H-1][0:OUT_W-1];

    int r;
    int c;
    int out_idx;
    int exp_r;
    int exp_c;
    int errors;
    logic [DATA_W-1:0] v00, v01, v10, v11, exp_max;

    initial begin
        errors  = 0;
        out_idx = 0;
        rst_n   = 1'b0;
        valid_in = 1'b0;
        pixel_in = '0;

        for (r = 0; r < IMG_H; r++) begin
            for (c = 0; c < IMG_W; c++) begin
                grid[r][c] = logic'(((r * 17 + c * 29 + 13) & 8'hFF));
            end
        end

        for (r = 0; r < OUT_H; r++) begin
            for (c = 0; c < OUT_W; c++) begin
                v00 = grid[2*r][2*c];
                v01 = grid[2*r][2*c + 1];
                v10 = grid[2*r + 1][2*c];
                v11 = grid[2*r + 1][2*c + 1];

                exp_max = v00;
                if (v01 > exp_max) exp_max = v01;
                if (v10 > exp_max) exp_max = v10;
                if (v11 > exp_max) exp_max = v11;
                exp_map[r][c] = exp_max;
            end
        end

        repeat (3) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;

        for (r = 0; r < IMG_H; r++) begin
            for (c = 0; c < IMG_W; c++) begin
                @(negedge clk);
                valid_in = 1'b1;
                pixel_in = grid[r][c];

                @(posedge clk);
                #1;

                if (valid_out) begin
                    exp_r = out_idx / OUT_W;
                    exp_c = out_idx % OUT_W;
                    if (pixel_out !== exp_map[exp_r][exp_c]) begin
                        $display("[FAIL] out[%0d][%0d] (idx=%0d): got=%0d exp=%0d",
                                 exp_r, exp_c, out_idx, pixel_out, exp_map[exp_r][exp_c]);
                        errors++;
                    end
                    out_idx++;
                end
            end
        end

        @(negedge clk);
        valid_in = 1'b0;
        pixel_in = '0;
        @(posedge clk);
        #1;

        if (out_idx !== (OUT_W * OUT_H)) begin
            $display("[FAIL] Expected %0d pooled outputs, got %0d", OUT_W * OUT_H, out_idx);
            errors++;
        end

        if (errors == 0)
            $display("[PASS] pool_2x2 verified (%0d outputs matched 2x2 max)!", out_idx);
        else
            $display("[FAIL] Completed with %0d error(s).", errors);

        $finish;
    end

endmodule