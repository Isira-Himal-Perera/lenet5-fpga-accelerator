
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
    output logic advance,
    output logic done
);


    // One row contains the entire 6 x 5 x 5 kernel for one output.
    // Read the last row as the next window is captured.
    logic [1199:0] kernels[0:15], coeff, win, pixels;
    logic signed [31:0] biases[0:15];
    initial begin
        $readmemh(WEIGHT_FILE,kernels);
        $readmemh(BIAS_FILE,biases);
    end
    logic busy;
    logic [3:0] row, tag[0:11];
    logic [11:0] valid;
    assign ready = !busy || row==15;
    assign advance = !busy || row>=14;
    integer i;
    always_ff @(posedge clk or negedge rst_n)
        if(!rst_n) begin
            busy<=0; row<=0; valid<=0;
        end else begin
            valid<={valid[10:0],busy};
            if(start && ready) begin busy<=1; row<=0; end
            else if(busy) begin row<=row+1'b1; if(row==15) busy<=0; end
        end
    always_ff @(posedge clk) begin
        if(start && ready) win<=window_in;
        pixels<=win;
        coeff<=kernels[row];
        tag[0]<=row;
        for(i=1;i<12;i=i+1) tag[i]<=tag[i-1];
    end

    // Stages 1..9. Pad odd leaves with zero, growing precision at each level.
    wire signed [24:0] tree[0:8][0:149];
    genvar j,d,k;
    generate
        for(j=0;j<150;j=j+1) begin: tap
            logic signed [16:0] prod;
            always_ff @(posedge clk)
                prod <= $signed({1'b0,pixels[j*8+:8]}) * $signed(coeff[j*8+:8]);
            assign tree[0][j]=prod;
        end
        for(d=1;d<=8;d=d+1) begin: level
            localparam PREV=(149>>(d-1))+1;
            for(k=0;k<(PREV+1)/2;k=k+1) begin: pair
                logic signed [16+d:0] subtotal;
                if(2*k+1<PREV) begin
                    always_ff @(posedge clk) subtotal<=tree[d-1][2*k][16+d:0]+tree[d-1][2*k+1][16+d:0];
                end else begin
                    always_ff @(posedge clk) subtotal<=tree[d-1][2*k][16+d:0];
                end
                assign tree[d][k]=subtotal;
            end
        end
    endgenerate

    logic signed [32:0] biased;
    logic [63:0] scaled;
    always_ff @(posedge clk) begin
        biased<=tree[8][0]+$signed(biases[tag[9]]);
        scaled<=biased[32] ? 64'd0 : biased[31:0]*REQUANT_M;
    end
    localparam HALF = (64'd1 << REQUANT_SHIFT) >> 1;
    wire [63:0] rem = scaled & ((64'd1 << REQUANT_SHIFT)-1);
    wire [63:0] q = scaled >> REQUANT_SHIFT;
    wire increment = REQUANT_SHIFT!=0 && (rem>HALF || (rem==HALF && q[0]));
    always_ff @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            valid_out<=0; done<=0; channel_out<=0; pixel_out<=0;
        end else begin
            valid_out<=valid[11];
            done<=valid[11] && tag[11]==NUM_FILTERS-1;
            if(valid[11]) begin
                channel_out<=tag[11];
                pixel_out<=q>=255 ? 8'hff : q[7:0]+increment;
            end
        end
    end
endmodule
