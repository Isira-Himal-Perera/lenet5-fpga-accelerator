
`timescale 1ns/1ps

module conv1 #(
    parameter DATA_W = 8,
    parameter NUM_FILTERS = 6,
    parameter integer FILTER_BASE = 0,
    parameter KERNEL_SIZE = 5,

    // Fixed-point requantization parameters.
    // Replace these with values calculated by Python.
    parameter [31:0] REQUANT_M = 32'd1,
    parameter REQUANT_SHIFT = 0,

    parameter WEIGHT_FILE = "rom/conv1_rows.hex",
    parameter BIAS_FILE   = "rom/conv1_bias8.hex"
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
    output logic advance,
    output logic done
);


    // Board configuration: 25 taps, unsigned 8-bit pixels, signed 8-bit weights.
    // Issue one channel per cycle. Ready indicates issue capacity while earlier
    // windows drain. Tags follow each channel through the registered tree.
    localparam C = 1;
    localparam ROWS = C*NUM_FILTERS;
    logic [199:0] weights [0:7];
    logic signed [31:0] biases [0:7];
    initial begin
        $readmemh(WEIGHT_FILE,weights);
        $readmemh(BIAS_FILE,biases);
    end
    logic [C*200-1:0] win;
    logic [2:0] ch;
    logic [3:0] filt;
    logic [(ROWS==1 ? 1 : $clog2(ROWS))-1:0] row;
    logic busy;
    // The final issue still reads the previous registered window.
    // A simultaneous start loads the following window for the next edge.
    assign ready = !busy || row==ROWS-1;
    assign advance = (ROWS==1) || !busy || row>=ROWS-2;
    logic [9:0] active, final_ch;
    logic [3:0] tag [0:9];
    integer t;
    always_ff @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            active<=0; final_ch<=0; busy<=0; ch<=0; filt<=0; row<=0;
        end else begin
            active<={active[8:0],busy};
            final_ch<={final_ch[8:0],ch==C-1};
            if(start && ready) begin
                busy<=1; row<=0; ch<=0; filt<=0;
            end else if(busy) begin
                row<=row+1'b1;
                if(ch==C-1) begin
                    ch<=0;
                    if(filt==NUM_FILTERS-1) busy<=0;
                    else filt<=filt+1'b1;
                end else ch<=ch+1'b1;
            end
        end
    end
    logic [199:0] pixels, coeff;
    (* multstyle = "logic" *) logic signed [16:0] p [0:24];
    integer i;
    always_ff @(posedge clk) begin
        if(start && ready) win<=window_in;
        tag[0]<=filt;
        for(t=1;t<10;t=t+1) tag[t]<=tag[t-1];
        if(busy) begin
            pixels<=win[ch*200+:200];
            coeff<=weights[FILTER_BASE + (ROWS==1 ? 0 : row)];
        end
        for(i=0;i<25;i=i+1)
            p[i]<=$signed({1'b0,pixels[i*8+:8]})*$signed(coeff[i*8+:8]);
    end
    // Each registered level adds one bit of precision.
    logic signed [17:0] level1 [0:12];
    always_ff @(posedge clk) begin
        level1[0] <= p[0] + p[1];
        level1[1] <= p[2] + p[3];
        level1[2] <= p[4] + p[5];
        level1[3] <= p[6] + p[7];
        level1[4] <= p[8] + p[9];
        level1[5] <= p[10] + p[11];
        level1[6] <= p[12] + p[13];
        level1[7] <= p[14] + p[15];
        level1[8] <= p[16] + p[17];
        level1[9] <= p[18] + p[19];
        level1[10] <= p[20] + p[21];
        level1[11] <= p[22] + p[23];
        level1[12] <= p[24];
    end
    logic signed [18:0] level2 [0:6];
    always_ff @(posedge clk) begin
        level2[0] <= level1[0] + level1[1];
        level2[1] <= level1[2] + level1[3];
        level2[2] <= level1[4] + level1[5];
        level2[3] <= level1[6] + level1[7];
        level2[4] <= level1[8] + level1[9];
        level2[5] <= level1[10] + level1[11];
        level2[6] <= level1[12];
    end
    logic signed [19:0] level3 [0:3];
    always_ff @(posedge clk) begin
        level3[0] <= level2[0] + level2[1];
        level3[1] <= level2[2] + level2[3];
        level3[2] <= level2[4] + level2[5];
        level3[3] <= level2[6];
    end
    logic signed [20:0] level4 [0:1];
    always_ff @(posedge clk) begin
        level4[0] <= level3[0] + level3[1];
        level4[1] <= level3[2] + level3[3];
    end
    logic signed [21:0] level5 [0:0];
    always_ff @(posedge clk) begin
        level5[0] <= level4[0] + level4[1];
    end

    // 150 * 255 * 128 fits in signed 24 bits. Preserve full bias precision.
    logic signed [23:0] acc,total;
    logic signed [32:0] biased;
    logic [31:0] channel_scale [0:5];
    initial $readmemh("rom/conv1_scale.hex",channel_scale);
    logic [31:0] multiplier_q;
    logic [63:0] scaled;
    wire signed [23:0] next_sum = acc + level5[0];
    always_ff @(posedge clk or negedge rst_n)
        if(!rst_n) acc<=0;
        else if(active[6]) acc<=final_ch[6] ? 24'sd0 : next_sum;
    always_ff @(posedge clk) begin
        total<=next_sum;
        multiplier_q<=channel_scale[FILTER_BASE+tag[7]];
        biased<=total+$signed(biases[FILTER_BASE + tag[7][2:0]]);
        scaled<=biased[32] ? 64'd0 : biased[31:0]*multiplier_q;
    end
    localparam HALF = (64'd1 << REQUANT_SHIFT) >> 1;
    wire [63:0] rem = scaled & ((64'd1 << REQUANT_SHIFT)-1);
    wire [63:0] q = scaled >> REQUANT_SHIFT;
    wire increment = REQUANT_SHIFT!=0 && (rem>=HALF);
    always_ff @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            valid_out<=0; done<=0; channel_out<=0; pixel_out<=0;
        end else begin
            valid_out<=active[9] && final_ch[9];
            done<=active[9] && final_ch[9] && tag[9]==NUM_FILTERS-1;
            if(active[9] && final_ch[9]) begin
                channel_out<=tag[9][2:0];
                pixel_out<=q>=255 ? 8'hff : q[7:0]+increment;
            end
        end
    end
endmodule
