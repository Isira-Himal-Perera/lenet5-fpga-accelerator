
`timescale 1ns/1ps

module feature_map_buffer #(
    parameter DATA_W = 8,
    parameter IMG_W  = 28,
    parameter IMG_H  = 28,
    parameter NUM_CHANNELS = 6
)(
    input  logic clk,
    input  logic rst_n,

    // Input from Conv1
    input  logic valid_in,
    input  logic [DATA_W-1:0] pixel_in,
    input  logic [2:0] channel_in,

    // Read interface for pooling
    input  logic read_enable,
    input  logic [4:0] read_row,
    input  logic [4:0] read_col,
    input  logic [2:0] read_channel,

    output logic [DATA_W-1:0] pixel_out,
    output logic valid_out,

    output logic frame_done
);

    // Six feature maps, each 28x28.
    logic [DATA_W-1:0] feature_map
        [0:NUM_CHANNELS-1][0:IMG_H-1][0:IMG_W-1];

    integer row_count;
    integer col_count;
    integer ch;
    integer r, c;

    // Store Conv1 outputs.
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            row_count <= 0;
            col_count <= 0;
            frame_done <= 0;
        end
        else begin
            frame_done <= 0;

            if (valid_in) begin
                feature_map[channel_in][row_count][col_count] <= pixel_in;

                if (channel_in == NUM_CHANNELS-1) begin
                    if (col_count == IMG_W-1) begin
                        col_count <= 0;

                        if (row_count == IMG_H-1) begin
                            row_count <= 0;
                            frame_done <= 1;
                        end
                        else begin
                            row_count <= row_count + 1;
                        end
                    end
                    else begin
                        col_count <= col_count + 1;
                    end
                end
            end
        end
    end

    // Read stored feature-map pixel.
    always_comb begin
        pixel_out = '0;
        valid_out = 0;

        if (read_enable &&
            read_channel < NUM_CHANNELS &&
            read_row < IMG_H &&
            read_col < IMG_W) begin

            pixel_out = feature_map[read_channel][read_row][read_col];
            valid_out = 1;
        end
    end

endmodule
