// All input channels advance together. Hold the line buffers while the
// upstream convolution engine serializes filters for the current window.
module conv_stage #(parameter C=1, F=6, W=32, M=5296765,
                    parameter WF="conv1_weights.hex", BF="conv1_bias.hex")(
    input logic clk, rst_n, enable,
    output logic [9:0] source_addr,
    input logic [C*8-1:0] source_pixels,
    input logic [9:0] read_addr,
    output wire [F*8-1:0] pooled_pixels,
    output wire [9:0] available, output logic complete
);
    localparam OUT=(W-4)/2;
    logic [10:0] consumed;
    wire [C-1:0] window_valid;
    wire [C*200-1:0] window_bus;
    localparam GROUPS=C==1 ? 6 : 4;
    localparam PER_GROUP=F/GROUPS;
    wire [GROUPS-1:0] ready,valid,advance,engine_done;
    wire [7:0] pixel[0:GROUPS-1];
    wire [$clog2(F)-1:0] filter[0:GROUPS-1];
    wire feed=enable && consumed<W*W && (&advance) && (C==1 || !window_valid[0]);
    assign source_addr=consumed[9:0] + ((C==1 && feed) ? 10'd1 : 10'd0);

    genvar c,r,k,g,f;
    generate
    for(c=0;c<C;c=c+1) begin: lines
        wire [7:0] taps[0:4][0:4];
        line_buffer_5x5 #(.IMG_W(W)) line_buf(clk,rst_n,feed,
            source_pixels[c*8+:8],taps,window_valid[c]);
        for(r=0;r<5;r=r+1) begin : tap_row
            for(k=0;k<5;k=k+1) begin : tap_col
                assign window_bus[(c*25+r*5+k)*8+:8]=taps[r][k];
            end
        end
    end
    if(C==1) begin : single_channel
        // Six engines each issue one fixed filter using distinct ROM offsets.
        for(g=0;g<GROUPS;g=g+1) begin: filter_group
            conv1 #(.NUM_FILTERS(PER_GROUP),.FILTER_BASE(g*PER_GROUP),
                .REQUANT_M(M),.REQUANT_SHIFT(32),.WEIGHT_FILE(WF),.BIAS_FILE(BF))
                engine(clk,rst_n,window_valid[0],window_bus,ready[g],pixel[g],filter[g],valid[g],advance[g],engine_done[g]);
        end
    end else begin : multi_channel
        for(g=0;g<GROUPS;g=g+1) begin: filter_group
            conv2 #(.NUM_FILTERS(PER_GROUP),.REQUANT_M(M),.REQUANT_SHIFT(32),
                .WEIGHT_FILE(g==0 ? "rom/conv2_0_weights.hex" :
                    g==1 ? "rom/conv2_1_weights.hex" :
                    g==2 ? "rom/conv2_2_weights.hex" : "rom/conv2_3_weights.hex"),
                .BIAS_FILE(g==0 ? "rom/conv2_0_bias.hex" :
                    g==1 ? "rom/conv2_1_bias.hex" :
                    g==2 ? "rom/conv2_2_bias.hex" : "rom/conv2_3_bias.hex"))
                engine(clk,rst_n,window_valid[0],window_bus,ready[g],pixel[g],filter[g],valid[g],advance[g],engine_done[g]);
        end
    end
    endgenerate

    always_ff @(posedge clk or negedge rst_n)
        if(!rst_n) consumed<=0;
        else if(feed) consumed<=consumed+1'b1;

    generate
    for(f=0;f<F;f=f+1) begin: bank
        wire [7:0] pooled;
        wire wr;
        logic [7:0] mem[0:OUT*OUT-1];
        logic [$clog2(OUT*OUT+1)-1:0] count;
        pool_2x2 #(.IMG_W(W-4),.IMG_H(W-4)) pooler(clk,rst_n,
            valid[f/PER_GROUP] && filter[f/PER_GROUP]==f%PER_GROUP,
            pixel[f/PER_GROUP],pooled,wr);
        always_ff @(posedge clk)
            if(wr) mem[count]<=pooled;
        always_ff @(posedge clk or negedge rst_n)
            if(!rst_n) count<=0;
            else if(wr) count<=count+1'b1;
        assign pooled_pixels[f*8+:8]=mem[read_addr];
        if(f==F-1) begin : last_bank
            assign complete=count==OUT*OUT;
            assign available=count;
        end
    end
    endgenerate
endmodule
