
`timescale 1ns/1ps

module line_buffer_5x5 #(
    parameter int DATA_W = 8,
    parameter int IMG_W  = 32
) (
    input  logic              clk,
    input  logic              rst_n,
    input  logic              valid_in,
    input  logic [DATA_W-1:0] pixel_in,

    output logic [DATA_W-1:0] win_out [0:4][0:4],
    output logic              window_valid
);

    logic [DATA_W-1:0] line0 [0:IMG_W-1];
    logic [DATA_W-1:0] line1 [0:IMG_W-1];
    logic [DATA_W-1:0] line2 [0:IMG_W-1];
    logic [DATA_W-1:0] line3 [0:IMG_W-1];

    logic [DATA_W-1:0] grid [0:4][0:4];

    int unsigned col_cnt;
    int unsigned row_cnt;

    integer i, j;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin

            col_cnt      <= 0;
            row_cnt      <= 0;
            window_valid <= 0;

            for (i = 0; i < 5; i++) begin
                for (j = 0; j < 5; j++) begin
                    grid[i][j] <= '0;
                end
            end

            for (i = 0; i < IMG_W; i++) begin
                line0[i] <= '0;
                line1[i] <= '0;
                line2[i] <= '0;
                line3[i] <= '0;
            end

        end else begin

            window_valid <= 0;

            if (valid_in) begin

                // Horizontal shift
                for (i = 0; i < 5; i++) begin
                    for (j = 0; j < 4; j++) begin
                        grid[i][j] <= grid[i][j+1];
                    end
                end

                // Capture vertical taps
                grid[0][4] <= line0[col_cnt];
                grid[1][4] <= line1[col_cnt];
                grid[2][4] <= line2[col_cnt];
                grid[3][4] <= line3[col_cnt];
                grid[4][4] <= pixel_in;

                // Update vertical line buffers
                line0[col_cnt] <= line1[col_cnt];
                line1[col_cnt] <= line2[col_cnt];
                line2[col_cnt] <= line3[col_cnt];
                line3[col_cnt] <= pixel_in;

                // Window availability
                if ((row_cnt >= 4) && (col_cnt >= 4))
                    window_valid <= 1;

                // Counters
                if (col_cnt == IMG_W-1) begin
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
