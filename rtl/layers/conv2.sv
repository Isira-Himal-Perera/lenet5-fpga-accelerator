
`timescale 1ns/1ps

module conv2 #(
    parameter DATA_W = 8,
    parameter NUM_INPUT_CHANNELS = 6,
    parameter NUM_FILTERS = 16,
    parameter KERNEL_SIZE = 5,

    // Fixed-point requantization parameters.
    parameter [31:0] REQUANT_M = 32'd1,
    parameter REQUANT_SHIFT = 0,

    parameter WEIGHT_FILE = "conv2_weights.hex",
    parameter BIAS_FILE   = "conv2_bias.hex"
)(
    input  logic clk,
    input  logic rst_n,

    input  logic start,

    // Complete 6-channel 5x5 input window.
    input  logic [
        NUM_INPUT_CHANNELS*KERNEL_SIZE*KERNEL_SIZE*DATA_W-1:0
    ] window_in,

    output logic ready,

    // Output pixel and filter identification.
    output logic [DATA_W-1:0] pixel_out,
    output logic [3:0] channel_out,

    output logic valid_out,
    output logic done
);

    localparam NUM_MACS = KERNEL_SIZE * KERNEL_SIZE;

    localparam TOTAL_WEIGHTS =
        NUM_FILTERS * NUM_INPUT_CHANNELS * NUM_MACS;

    // ------------------------------------------------
    // Weight and bias memories
    // ------------------------------------------------

    logic signed [7:0] weights [0:TOTAL_WEIGHTS-1];

    logic signed [31:0] biases [0:NUM_FILTERS-1];

    initial begin
        $readmemh(WEIGHT_FILE, weights);
        $readmemh(BIAS_FILE, biases);
    end

    // ------------------------------------------------
    // Input window register
    // ------------------------------------------------

    logic [
        NUM_INPUT_CHANNELS*NUM_MACS*DATA_W-1:0
    ] window_reg;

    // ------------------------------------------------
    // Controller registers
    // ------------------------------------------------

    logic [2:0] input_channel;
    logic [3:0] filter_channel;

    logic busy;

    assign ready = ~busy;

    // ------------------------------------------------
    // Multiplier outputs
    // ------------------------------------------------

    logic signed [16:0] products [0:NUM_MACS-1];

    integer i;

    // Select one input channel and calculate 25 MAC
    // products for the currently selected filter.
    always_comb begin

        for (i = 0; i < NUM_MACS; i = i + 1) begin

            products[i] =
                $signed({
                    1'b0,
                    window_reg[
                        (input_channel*NUM_MACS+i)*DATA_W
                        +: DATA_W
                    ]
                }) *
                weights[
                    filter_channel*NUM_INPUT_CHANNELS*NUM_MACS
                    + input_channel*NUM_MACS
                    + i
                ];

        end

    end

    // ------------------------------------------------
    // Sum of 25 multiplication results
    // ------------------------------------------------

    logic signed [39:0] sum_products;

    always_comb begin

        sum_products = 40'sd0;

        for (integer j = 0; j < NUM_MACS; j = j + 1) begin

            sum_products = sum_products + products[j];

        end

    end

    // ------------------------------------------------
    // Partial sum accumulator
    // ------------------------------------------------

    logic signed [39:0] accumulator;

    logic signed [39:0] accumulator_next;

    logic signed [39:0] accumulator_with_bias;

    always_comb begin

        accumulator_next = accumulator + sum_products;

        accumulator_with_bias =
            accumulator_next +
            {{8{biases[filter_channel][31]}},
              biases[filter_channel]};

    end

    // ------------------------------------------------
    // ReLU and fixed-point requantization
    // ------------------------------------------------

    function automatic logic [7:0] requantize(
        input logic signed [39:0] acc
    );

        logic signed [63:0] scaled;

        logic [63:0] quotient;
        logic [63:0] remainder;
        logic [63:0] half;

        begin

            if (acc <= 0) begin

                requantize = 8'd0;

            end
            else begin

                scaled =
                    $signed(acc) *
                    $signed({32'd0, REQUANT_M});

                if (REQUANT_SHIFT == 0) begin

                    quotient = scaled[63:0];

                end
                else begin

                    quotient = $unsigned(scaled) >> REQUANT_SHIFT;

                    remainder =
                        $unsigned(scaled) &
                        ((64'd1 << REQUANT_SHIFT) - 1);

                    half = 64'd1 << (REQUANT_SHIFT-1);

                    // Round to nearest, ties to even.
                    if ((remainder > half) ||
                        ((remainder == half) && quotient[0])) begin

                        quotient = quotient + 1'b1;

                    end

                end

                // Saturation.
                if (quotient > 64'd255)
                    requantize = 8'd255;
                else
                    requantize = quotient[7:0];

            end

        end

    endfunction

    // ------------------------------------------------
    // Main controller
    // ------------------------------------------------

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            window_reg    <= '0;

            input_channel <= 0;
            filter_channel <= 0;

            accumulator   <= 0;

            busy          <= 0;

            pixel_out     <= 0;
            channel_out   <= 0;

            valid_out     <= 0;
            done          <= 0;

        end
        else begin

            valid_out <= 0;
            done      <= 0;

            // Accept a new complete input window.
            if (start && ready) begin

                window_reg     <= window_in;

                input_channel  <= 0;
                filter_channel <= 0;

                accumulator    <= 0;

                busy           <= 1;

            end

            else if (busy) begin

                // Accumulate the current input channel.
                if (input_channel == NUM_INPUT_CHANNELS-1) begin

                    // All six input channels have been processed.
                    // Add bias and generate one output pixel.

                    pixel_out <= requantize(accumulator_with_bias);

                    channel_out <= filter_channel;

                    valid_out <= 1;

                    // Prepare for the next output filter.
                    input_channel <= 0;
                    accumulator <= 0;

                    if (filter_channel == NUM_FILTERS-1) begin

                        filter_channel <= 0;

                        busy <= 0;
                        done <= 1;

                    end
                    else begin

                        filter_channel <= filter_channel + 1'b1;

                    end

                end
                else begin

                    // Save partial sum and move to next input channel.

                    accumulator <= accumulator_next;

                    input_channel <= input_channel + 1'b1;

                end

            end

        end

    end

endmodule
