`timescale 1ns/1ps

module pool_2x2 #(
    parameter int DATA_W = 8,
    parameter int IMG_W  = 28,
    parameter int IMG_H  = 28
) (
    input  logic              clk,
    input  logic              rst_n,
    input  logic              valid_in,
    input  logic [DATA_W-1:0] pixel_in,
    output logic [DATA_W-1:0] pixel_out,
    output logic              valid_out
);

    logic [DATA_W-1:0] prev_row [0:IMG_W-1]; // line buffer for previous row of pixels
    logic [DATA_W-1:0] pixel_hold;
    logic [DATA_W-1:0] out_reg;
    logic              valid_reg;

    int col_cnt; // column counter for current pixel in row
    int row_cnt; // row counter for current pixel in column
    int x;      // column index for grid and line buffers

    function automatic logic [DATA_W-1:0] max2(
        input logic [DATA_W-1:0] a,
        input logic [DATA_W-1:0] b
    );
        max2 = (a >= b) ? a : b;
    endfunction

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            col_cnt    <= 0;
            row_cnt    <= 0;
            pixel_hold <= '0;
            out_reg    <= '0;
            valid_reg  <= 1'b0;

            for (x = 0; x < IMG_W; x++) begin
                prev_row[x] <= '0;
            end
        end else begin
            valid_reg <= 1'b0;

            if (valid_in) begin
                // Save current pixel in line buffer for next row
                prev_row[col_cnt] <= pixel_in;

                // Hold left pixel on even columns for right pixel on odd columns
                if (col_cnt[0] == 1'b0) begin
                    pixel_hold <= pixel_in;
                end

                // Emit max of 2x2 patch at bottom-right corner (odd row, odd col)
                if ((row_cnt[0] == 1'b1) && (col_cnt[0] == 1'b1)) begin
                    logic [DATA_W-1:0] m_top;
                    logic [DATA_W-1:0] m_bot;
                    m_top     = max2(prev_row[col_cnt - 1], prev_row[col_cnt]);
                    m_bot     = max2(pixel_hold, pixel_in);
                    out_reg   <= max2(m_top, m_bot);
                    valid_reg <= 1'b1;
                end

                // Advance coordinates
                if (col_cnt == IMG_W - 1) begin
                    col_cnt <= 0;
                    row_cnt <= row_cnt + 1;
                end else begin
                    col_cnt <= col_cnt + 1;
                end
            end
        end
    end

    assign pixel_out = out_reg;
    assign valid_out = valid_reg;

endmodule