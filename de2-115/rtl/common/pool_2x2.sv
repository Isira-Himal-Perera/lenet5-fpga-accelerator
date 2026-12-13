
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

    // Previous image row
    logic [DATA_W-1:0] prev_row [0:IMG_W-1];

    // Hold left pixels of the 2x2 window
    logic [DATA_W-1:0] pixel_hold;
    logic [DATA_W-1:0] top_left_hold;

    logic [DATA_W-1:0] out_reg;
    logic              valid_reg;

    int col_cnt;
    int row_cnt;
    int x;

    function automatic logic [DATA_W-1:0] max2(
        input logic [DATA_W-1:0] a,
        input logic [DATA_W-1:0] b
    );
        return (a >= b) ? a : b;
    endfunction

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin

            col_cnt       <= 0;
            row_cnt       <= 0;
            pixel_hold    <= '0;
            top_left_hold <= '0;
            out_reg       <= '0;
            valid_reg     <= 0;

            for (x = 0; x < IMG_W; x++) begin
                prev_row[x] <= '0;
            end

        end else begin

            valid_reg <= 0;

            if (valid_in && (row_cnt < IMG_H)) begin

                // Save left pixels on even columns
                if (col_cnt[0] == 0) begin
                    top_left_hold <= prev_row[col_cnt];
                    pixel_hold    <= pixel_in;
                end

                // Calculate 2x2 maximum at bottom-right pixel
                if ((row_cnt[0] == 1) && (col_cnt[0] == 1)) begin

                    out_reg <= max2(
                        max2(top_left_hold, prev_row[col_cnt]),
                        max2(pixel_hold, pixel_in)
                    );

                    valid_reg <= 1;
                end

                // Update previous row buffer
                prev_row[col_cnt] <= pixel_in;

                // Advance counters
                if (col_cnt == IMG_W-1) begin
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
