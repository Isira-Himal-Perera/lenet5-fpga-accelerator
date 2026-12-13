
`timescale 1ns/1ps

module fc1 #(
    parameter DATA_W = 8,
    parameter INPUT_SIZE = 400,
    parameter OUTPUT_SIZE = 120,
    parameter NUM_MACS = 16,

    // Fixed-point requantization parameters.
    parameter [31:0] REQUANT_M = 32'd1,
    parameter REQUANT_SHIFT = 0,

    parameter WEIGHT_FILE = "fc1_weights.hex",
    parameter BIAS_FILE   = "fc1_bias.hex"
)(
    input logic clk,
    input logic rst_n,

    input logic start,

    // Complete flattened Pool2 output.
    input logic [INPUT_SIZE*DATA_W-1:0] input_vector,

    output logic ready,

    // Output interface.
    output logic [DATA_W-1:0] pixel_out,
    output logic [6:0] neuron_out,
    output logic valid_out,
    output logic done
);

    // ------------------------------------------------
    // Parameters
    // ------------------------------------------------

    localparam NUM_GROUPS =
        (INPUT_SIZE + NUM_MACS - 1) / NUM_MACS;

    // ------------------------------------------------
    // Weight and bias memories
    // ------------------------------------------------

    logic signed [7:0] weights
        [0:OUTPUT_SIZE*INPUT_SIZE-1];

    logic signed [31:0] biases
        [0:OUTPUT_SIZE-1];

    initial begin
        $readmemh(WEIGHT_FILE, weights);
        $readmemh(BIAS_FILE, biases);
    end

    // ------------------------------------------------
    // Input registers
    // ------------------------------------------------

    logic [INPUT_SIZE*DATA_W-1:0] input_reg;

    // ------------------------------------------------
    // Controller registers
    // ------------------------------------------------

    logic [6:0] neuron;
    logic [5:0] group_count;

    logic busy;

    assign ready = ~busy;

    // ------------------------------------------------
    // Multiplier outputs
    // ------------------------------------------------

    logic signed [16:0] products [0:NUM_MACS-1];

    integer i;

    // Calculate 16 multiplications in parallel.
    always_comb begin

        for (i = 0; i < NUM_MACS; i = i + 1) begin

            if ((group_count * NUM_MACS + i) < INPUT_SIZE) begin

                products[i] =
                    $signed({
                        1'b0,
                        input_reg[
                            (group_count*NUM_MACS+i)*DATA_W
                            +: DATA_W
                        ]
                    }) *
                    weights[
                        neuron*INPUT_SIZE +
                        group_count*NUM_MACS+i
                    ];

            end
            else begin

                products[i] = 17'sd0;

            end

        end

    end

    // ------------------------------------------------
    // Sum 16 multiplication results
    // ------------------------------------------------

    logic signed [39:0] sum_products;

    always_comb begin

        sum_products = 40'sd0;

        for (integer j = 0; j < NUM_MACS; j = j + 1) begin

            sum_products = sum_products + products[j];

        end

    end

    // ------------------------------------------------
    // Accumulator
    // ------------------------------------------------

    logic signed [39:0] accumulator;
    logic signed [39:0] accumulator_next;

    logic signed [39:0] accumulator_with_bias;

    always_comb begin

        accumulator_next = accumulator + sum_products;

        accumulator_with_bias =
            accumulator_next +
            {{8{biases[neuron][31]}}, biases[neuron]};

    end

    // ------------------------------------------------
    // ReLU and requantization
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

                    quotient = $unsigned(scaled);

                end
                else begin

                    quotient =
                        $unsigned(scaled) >> REQUANT_SHIFT;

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

                if (quotient > 255)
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

            input_reg <= '0;

            neuron <= 0;
            group_count <= 0;

            accumulator <= 0;

            busy <= 0;

            pixel_out <= 0;
            neuron_out <= 0;

            valid_out <= 0;
            done <= 0;

        end
        else begin

            valid_out <= 0;
            done <= 0;

            // Accept input vector.
            if (start && ready) begin

                input_reg <= input_vector;

                neuron <= 0;
                group_count <= 0;

                accumulator <= 0;

                busy <= 1;

            end

            else if (busy) begin

                // Process one group of 16 inputs.
                if (group_count == NUM_GROUPS-1) begin

                    // Final group: include bias.
                    pixel_out <= requantize(accumulator_with_bias);

                    neuron_out <= neuron;

                    valid_out <= 1;

                    group_count <= 0;
                    accumulator <= 0;

                    if (neuron == OUTPUT_SIZE-1) begin

                        neuron <= 0;

                        busy <= 0;
                        done <= 1;

                    end
                    else begin

                        neuron <= neuron + 1'b1;

                    end

                end
                else begin

                    accumulator <= accumulator_next;

                    group_count <= group_count + 1'b1;

                end

            end

        end

    end

endmodule
