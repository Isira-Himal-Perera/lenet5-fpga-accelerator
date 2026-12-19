
`timescale 1ns/1ps

module pool2 #(
    parameter DATA_W = 8,
    parameter IMG_W = 10,
    parameter IMG_H = 10,
    parameter NUM_CHANNELS = 16
)(
    input  logic clk,
    input  logic rst_n,

    input  logic start,

    // Input feature-map memory write interface
    input  logic valid_in,
    input  logic [DATA_W-1:0] pixel_in,
    input  logic [3:0] channel_in,

    // Control signals
    output logic busy,
    output logic done,

    // Output feature-map read interface
    input  logic read_enable,
    input  logic [2:0] read_row,
    input  logic [2:0] read_col,
    input  logic [3:0] read_channel,

    output logic [DATA_W-1:0] pixel_out,
    output logic valid_out
);

    localparam OUT_W = IMG_W / 2;
    localparam OUT_H = IMG_H / 2;

    // ------------------------------------------------
    // Feature-map memories
    // ------------------------------------------------

    logic [DATA_W-1:0] feature_map
        [0:NUM_CHANNELS-1][0:IMG_H-1][0:IMG_W-1];

    logic [DATA_W-1:0] pooled_map
        [0:NUM_CHANNELS-1][0:OUT_H-1][0:OUT_W-1];

    // ------------------------------------------------
    // Input memory write address
    // ------------------------------------------------

    logic [3:0] write_channel;
    logic [3:0] write_row;
    logic [3:0] write_col;

    // ------------------------------------------------
    // Pooling controller
    // ------------------------------------------------

    logic [3:0] channel;
    logic [2:0] row;
    logic [2:0] col;

    logic [DATA_W-1:0] p00, p01, p10, p11;
    logic [DATA_W-1:0] max_value;

    // ------------------------------------------------
    // Input feature-map storage
    // ------------------------------------------------

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            write_channel <= 0;
            write_row <= 0;
            write_col <= 0;

        end
        else if (valid_in) begin

            feature_map[write_channel][write_row][write_col]
                <= pixel_in;

            if (write_col == IMG_W-1) begin

                write_col <= 0;

                if (write_row == IMG_H-1) begin

                    write_row <= 0;

                    if (write_channel == NUM_CHANNELS-1)
                        write_channel <= 0;
                    else
                        write_channel <= write_channel + 1'b1;

                end
                else begin

                    write_row <= write_row + 1'b1;

                end

            end
            else begin

                write_col <= write_col + 1'b1;

            end

        end

    end

    // ------------------------------------------------
    // Calculate maximum of 2x2 window
    // ------------------------------------------------

    always_comb begin

        p00 = feature_map[channel][2*row][2*col];

        p01 = feature_map[channel][2*row][2*col+1];

        p10 = feature_map[channel][2*row+1][2*col];

        p11 = feature_map[channel][2*row+1][2*col+1];

        max_value = p00;

        if (p01 > max_value)
            max_value = p01;

        if (p10 > max_value)
            max_value = p10;

        if (p11 > max_value)
            max_value = p11;

    end

    // ------------------------------------------------
    // Pooling controller
    // ------------------------------------------------

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            channel <= 0;
            row <= 0;
            col <= 0;

            busy <= 0;
            done <= 0;

        end
        else begin

            done <= 0;

            if (start && !busy) begin

                channel <= 0;
                row <= 0;
                col <= 0;

                busy <= 1;

            end

            else if (busy) begin

                pooled_map[channel][row][col] <= max_value;

                if (col == OUT_W-1) begin

                    col <= 0;

                    if (row == OUT_H-1) begin

                        row <= 0;

                        if (channel == NUM_CHANNELS-1) begin

                            channel <= 0;

                            busy <= 0;
                            done <= 1;

                        end
                        else begin

                            channel <= channel + 1'b1;

                        end

                    end
                    else begin

                        row <= row + 1'b1;

                    end

                end
                else begin

                    col <= col + 1'b1;

                end

            end

        end

    end

    // ------------------------------------------------
    // Output memory read interface
    // ------------------------------------------------

    always_comb begin

        pixel_out = '0;
        valid_out = 0;

        if (read_enable &&
            read_channel < NUM_CHANNELS &&
            read_row < OUT_H &&
            read_col < OUT_W) begin

            pixel_out =
                pooled_map[read_channel][read_row][read_col];

            valid_out = 1;

        end

    end

endmodule
