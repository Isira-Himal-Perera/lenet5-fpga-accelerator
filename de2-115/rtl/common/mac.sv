`timescale 1ns/1ps

module mac #(
    parameter int DATA_W   = 8,
    parameter int ACC_W    = 32,
    parameter bit SIGNED_A = 1'b0, // 1: signed A, 0: unsigned A (zero-extended)
    parameter bit SIGNED_B = 1'b1  // 1: signed B, 0: unsigned B (zero-extended)
) (
    input  logic                        clk,
    input  logic                        rst_n,
    input  logic                        clear_acc,
    input  logic                        valid_in,
    input  logic [DATA_W-1:0]           a_in,
    input  logic [DATA_W-1:0]           b_in,
    output logic signed [ACC_W-1:0]     acc_out,
    output logic                        valid_out
);

    localparam int PROD_W = 2 * DATA_W;

    logic signed [DATA_W:0]     a_ext; 
    logic signed [DATA_W:0]     b_ext;
    logic signed [PROD_W:0]     prod_s;
    logic signed [ACC_W-1:0]    acc_reg;
    logic                       valid_q;

    // Extend inputs to signed values based on SIGNED_A and SIGNED_B parameters
    always_comb begin
        if (SIGNED_A)
            a_ext = {a_in[DATA_W-1], a_in};
        else
            a_ext = {1'b0, a_in};

        if (SIGNED_B)
            b_ext = {b_in[DATA_W-1], b_in};
        else
            b_ext = {1'b0, b_in};

        prod_s = a_ext * b_ext;
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            acc_reg <= '0;
            valid_q <= 1'b0;
        end else begin
            valid_q <= valid_in;

            if (clear_acc) begin
                acc_reg <= valid_in ? ACC_W'(prod_s) : '0;
            end else if (valid_in) begin
                acc_reg <= acc_reg + ACC_W'(prod_s);
            end
        end
    end

    assign acc_out   = acc_reg;
    assign valid_out = valid_q;

endmodule