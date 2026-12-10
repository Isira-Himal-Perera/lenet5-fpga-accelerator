
`timescale 1ns/1ps

module pool1 #(
    parameter DATA_W = 8,
    parameter IMG_W = 28,
    parameter IMG_H = 28,
    parameter NUM_CHANNELS = 6
)(
    input  logic clk,
    input  logic rst_n,
    input  logic start,

    output logic busy,
    output logic done
);

    localparam OUT_W = IMG_W / 2;
    localparam OUT_H = IMG_H / 2;

    // Input feature maps from Conv1.
    logic [DATA_W-1:0] feature_map
        [0:NUM_CHANNELS-1][0:IMG_H-1][0:IMG_W-1];

    // Output feature maps after pooling.
    logic [DATA_W-1:0] pooled_map
        [0:NUM_CHANNELS-1][0:OUT_H-1][0:OUT_W-1];

    integer channel;
    integer row;
    integer col;

    logic [DATA_W-1:0] p00, p01, p10, p11;
    logic [DATA_W-1:0] max_value;

    // Find maximum of four pixels.
    always_comb begin
        p00 = feature_map[channel][2*row][2*col];
        p01 = feature_map[channel][2*row][2*col+1];
        p10 = feature_map[channel][2*row+1][2*col];
        p11 = feature_map[channel][2*row+1][2*col+1];

        max_value = p00;

        if (p01 > max_value) max_value = p01;
        if (p10 > max_value) max_value = p10;
        if (p11 > max_value) max_value = p11;
    end

    // Pooling controller.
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
                            channel <= channel + 1;
                        end
                    end
                    else begin
                        row <= row + 1;
                    end
                end
                else begin
                    col <= col + 1;
                end
            end
        end
    end

endmodule
