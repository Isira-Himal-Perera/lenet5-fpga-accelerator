
`timescale 1ns/1ps

module conv1 #(
    parameter DATA_W = 8,
    parameter NUM_FILTERS = 6,
    parameter KERNEL_SIZE = 5,

    // Fixed-point requantization parameters.
    // Replace these with values calculated by Python.
    parameter [31:0] REQUANT_M = 32'd1,
    parameter REQUANT_SHIFT = 0,

    parameter WEIGHT_FILE = "conv1_weights.hex",
    parameter BIAS_FILE   = "conv1_bias.hex"
)(
    input  logic clk,
    input  logic rst_n,

    // Start calculation when ready is high.
    input  logic start,
    input  logic [KERNEL_SIZE*KERNEL_SIZE*DATA_W-1:0] window_in,

    output logic ready,

    // One output for each filter.
    output logic [DATA_W-1:0] pixel_out,
    output logic [2:0] channel_out,
    output logic valid_out,
    output logic done
);

    localparam NUM_MACS = KERNEL_SIZE * KERNEL_SIZE;

    // Weight memory: 6 filters x 25 weights.
    logic signed [7:0] weights [0:NUM_FILTERS*NUM_MACS-1];

    // Bias memory: 6 signed 32-bit values.
    logic signed [31:0] biases [0:NUM_FILTERS-1];

    // Registered input window.
    logic [KERNEL_SIZE*KERNEL_SIZE*DATA_W-1:0] window_reg;

    logic [2:0] channel;
    logic busy;

    // Multiplier outputs.
    logic signed [16:0] products [0:NUM_MACS-1];

    // Accumulator.
    logic signed [39:0] acc_comb;

    integer i;

    // Load exported parameters.
    initial begin
        $readmemh(WEIGHT_FILE, weights);
        $readmemh(BIAS_FILE, biases);
    end

    // Generate 25 multiplications for the selected filter.
    always_comb begin
        for (i = 0; i < NUM_MACS; i = i + 1) begin
            products[i] =
                $signed({1'b0, window_reg[i*DATA_W +: DATA_W]}) *
                $signed(weights[channel*NUM_MACS + i]);
        end
    end

    // Sum all products and add the selected bias.
    always_comb begin
        acc_comb = {{8{biases[channel][31]}}, biases[channel]};

        for (integer j = 0; j < NUM_MACS; j = j + 1) begin
            acc_comb = acc_comb + products[j];
        end
    end

    // ReLU + fixed-point requantization + saturation.
    function automatic logic [7:0] requantize(
        input logic signed [39:0] acc
    );
        logic signed [63:0] scaled;

        begin
            if (acc <= 0) begin
                requantize = 8'd0;
            end
            else if (REQUANT_SHIFT == 0) begin
                scaled = $signed(acc) * $signed({1'b0, REQUANT_M});

                if (scaled > 255)
                    requantize = 8'd255;
                else
                    requantize = scaled[7:0];
            end
            else begin
                scaled = $signed(acc) * $signed({1'b0, REQUANT_M});

                // Round to nearest, ties upward.
                scaled = scaled + (64'sd1 <<< (REQUANT_SHIFT-1));
                scaled = scaled >>> REQUANT_SHIFT;

                if (scaled > 255)
                    requantize = 8'd255;
                else
                    requantize = scaled[7:0];
            end
        end
    endfunction

    assign ready = ~busy;

    // Controller.
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            window_reg <= '0;
            channel    <= 0;
            busy       <= 0;

            pixel_out  <= 0;
            channel_out <= 0;
            valid_out  <= 0;
            done       <= 0;
        end
        else begin
            valid_out <= 0;
            done      <= 0;

            // Accept a new window.
            if (start && ready) begin
                window_reg <= window_in;
                channel    <= 0;
                busy       <= 1;
            end

            // Calculate one filter per clock cycle.
            else if (busy) begin
                pixel_out  <= requantize(acc_comb);
                channel_out <= channel;
                valid_out  <= 1;

                if (channel == NUM_FILTERS-1) begin
                    busy <= 0;
                    done <= 1;
                end
                else begin
                    channel <= channel + 1'b1;
                end
            end
        end
    end

endmodule
