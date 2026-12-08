`timescale 1ns/1ps

module line_buffer_5x5 #(
    parameter int DATA_W = 8,
    parameter int IMG_W  = 32
) (
    input  logic              clk,
    input  logic              rst_n,
    input  logic              valid_in,
    input  logic [DATA_W-1:0] pixel_in,
    output logic [DATA_W-1:0] win_out [0:4][0:4], // row 0 = oldest row, row 4 = newest row
    output logic              window_valid
);

    // 4 line buffers each holding IMG_W pixels
    logic [DATA_W-1:0] line0 [0:IMG_W-1];
    logic [DATA_W-1:0] line1 [0:IMG_W-1];
    logic [DATA_W-1:0] line2 [0:IMG_W-1];
    logic [DATA_W-1:0] line3 [0:IMG_W-1];

    // 5x5 shift register grid: [row][col], col 4 = newest pixel in that row
    logic [DATA_W-1:0] grid [0:4][0:4];

    int col_cnt;    // column counter for current pixel in row
    int row_cnt;    // row counter for current pixel in column
    int x;          // column index for grid and line buffers
    int y;          // row index for grid and line buffers

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            col_cnt      <= 0;
            row_cnt      <= 0;
            window_valid <= 1'b0;

            for (y = 0; y < 5; y++) begin
                for (x = 0; x < 5; x++) begin
                    grid[y][x] <= '0;
                end
            end

            for (x = 0; x < IMG_W; x++) begin
                line0[x] <= '0;
                line1[x] <= '0;
                line2[x] <= '0;
                line3[x] <= '0;
            end
        end else begin
            window_valid <= 1'b0;

            if (valid_in) begin
                // Shift 5x5 grid horizontally across each row
                for (y = 0; y < 5; y++) begin
                    grid[y][0] <= grid[y][1];
                    grid[y][1] <= grid[y][2];
                    grid[y][2] <= grid[y][3];
                    grid[y][3] <= grid[y][4];
                end

                // Vertical column taps from previous lines + current pixel_in
                grid[0][4] <= line0[col_cnt];
                grid[1][4] <= line1[col_cnt];
                grid[2][4] <= line2[col_cnt];
                grid[3][4] <= line3[col_cnt];
                grid[4][4] <= pixel_in;

                // Cascade line buffers at current column index
                line0[col_cnt] <= line1[col_cnt];
                line1[col_cnt] <= line2[col_cnt];
                line2[col_cnt] <= line3[col_cnt];
                line3[col_cnt] <= pixel_in;

                // Valid once row_cnt >= 4 (5th row) and col_cnt >= 4 (5th column)
                if ((row_cnt >= 4) && (col_cnt >= 4)) begin
                    window_valid <= 1'b1;
                end

                // Advance row/column counters
                if (col_cnt == IMG_W - 1) begin
                    col_cnt <= 0;
                    row_cnt <= row_cnt + 1;
                end else begin
                    col_cnt <= col_cnt + 1;
                end
            end
        end
    end

    always_comb begin
        for (int r = 0; r < 5; r++) begin
            for (int c = 0; c < 5; c++) begin
                win_out[r][c] = grid[r][c];
            end
        end
    end

endmodule