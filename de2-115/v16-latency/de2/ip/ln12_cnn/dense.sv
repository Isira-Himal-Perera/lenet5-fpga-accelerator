// Each ROM word holds one coefficient for each parallel output neuron.
// Synchronous ROM read -> registered product -> lane accumulator.
module dense #(parameter N=400, O=120, LANES=8, M=5084164,
               parameter POOL2_ADDRESS=0, WF="rom/fc1.hex", BF="../sw/export/fc1_bias.hex")(
    input logic clk,rst_n,start,
    output wire [$clog2(N)-1:0] addr,
    input logic [7:0] activation,
    output wire [O*8-1:0] features,
    output wire [O*32-1:0] scores,
    output logic done, input wire available, output logic first_group_valid
);
    localparam GROUPS=(O+LANES-1)/LANES;
    logic [LANES*8-1:0] weights[0:GROUPS*N-1], word_q;
    logic signed [31:0] bias[0:O-1];
    initial begin
        $readmemh(WF,weights);
        $readmemh(BF,bias);
    end
    typedef enum logic[2:0] {IDLE,ISSUE,DRAIN,BIAS_SUM,SCALE,FLUSH,WRITE,NEXT_GROUP} state_t;
    state_t state;
    // Four MAC lanes share a scale pipeline. Allow two clocks
    // for the registered selector and product before capturing each result.
    logic [2:0] phase;
    always_ff @(posedge clk or negedge rst_n)
        if(!rst_n) phase<=0;
        else if(state==SCALE) phase<=phase+1'b1;
        else phase<=0;
    logic [$clog2(N)-1:0] term;
    logic [$clog2(GROUPS+1)-1:0] group_id;
    logic [$clog2(GROUPS*N)-1:0] weight_addr;
    logic [7:0] pixel_q;
    logic valid1,valid2,last1,last2;
    // FC1 streams spatial positions as soon as all 16 Pool2 banks have written.
    // Each channel is consumed twice, once per group of 60 output neurons.
    // Consumers may read group zero after WRITE commits its features.
    always_ff @(posedge clk or negedge rst_n)
        if(!rst_n) first_group_valid<=0;
        else if(start) first_group_valid<=0;
        else if(state==WRITE && group_id==0) first_group_valid<=1;
    wire issue = state==ISSUE && available;
    wire finish_issue = term==N-1 && (!POOL2_ADDRESS || weight_addr[0]);
    generate
        if (POOL2_ADDRESS) begin : pool2_counter
            logic [4:0] offset;
            logic [3:0] bank;
            assign addr={bank,offset};
            always_ff @(posedge clk or negedge rst_n)
                if(!rst_n) begin offset<=0; bank<=0; end
                else if(state==IDLE) begin offset<=0; bank<=0; end
                else if(issue && weight_addr[0] && !finish_issue) begin
                    bank<=bank+1'b1;
                    if(bank==15) offset<=offset+1'b1;
                end
        end else begin : linear_counter
            assign addr=term;
        end
    endgenerate
    always_ff @(posedge clk) begin
        word_q<=weights[weight_addr];
        pixel_q<=activation;
    end
    always_ff @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            state<=IDLE; done<=0; term<=0; group_id<=0; weight_addr<=0;
            valid1<=0; valid2<=0; last1<=0; last2<=0;
        end else begin
            done<=0;
            valid1<=issue;
            valid2<=valid1;
            last1<=finish_issue;
            last2<=last1;
            case(state)
                IDLE: if(start) begin
                    group_id<=0; term<=0; weight_addr<=0; state<=ISSUE;
                end
                ISSUE: if(available) begin
                    weight_addr<=weight_addr+1'b1;
                    if(finish_issue) state<=DRAIN;
                    else if(!POOL2_ADDRESS || weight_addr[0]) term<=term+1'b1;
                end
                DRAIN: if(valid2 && last2) state<=BIAS_SUM;
                BIAS_SUM: state<=SCALE;
                SCALE: if(M==0) state<=WRITE;
                       else if(phase==5) state<=FLUSH;
                FLUSH: state<=WRITE;
                WRITE: state<=NEXT_GROUP;
                NEXT_GROUP: if(group_id==GROUPS-1) begin done<=1; state<=IDLE; end
                    else begin group_id<=group_id+1'b1; term<=0; state<=POOL2_ADDRESS ? BIAS_SUM : ISSUE; end
                default: state<=IDLE;
            endcase
        end
    end
    wire signed [31:0] values[0:LANES-1];
    wire [7:0] quant[0:LANES-1];
    genvar j,k;
    generate
    for(j=0;j<LANES;j=j+4) begin: shared_scale
        localparam B=(j+1<LANES) ? j+1 : j;
        localparam D=(j+2<LANES) ? j+2 : j;
        localparam E=(j+3<LANES) ? j+3 : j;
        logic signed [31:0] selected;
        logic signed [63:0] scaled;
        always_ff @(posedge clk) begin
            case(phase[1:0])
                0: selected<=values[j];
                1: selected<=values[B];
                2: selected<=values[D];
                default: selected<=values[E];
            endcase
            scaled<=selected*$signed(M);
        end
        wire [31:0] rounded=scaled[63:32]+
            ((scaled[31:0]>32'h80000000) ||
             (scaled[31:0]==32'h80000000 && scaled[32]));
        wire [7:0] clipped=scaled[63] ? 8'd0 : ((rounded>255) ? 8'd255 : rounded[7:0]);
        for(k=0;k<4;k=k+1) begin: slots
            if(j+k<LANES) begin: slot
                logic [7:0] held;
                always_ff @(posedge clk)
                    if(state==SCALE && phase==k+2) held<=clipped;
                assign quant[j+k]=M==0 ? 8'd0 : held;
            end
        end
    end
    endgenerate
    genvar l,o;
    generate
    for(l=0;l<LANES;l=l+1) begin: lane
        logic signed [16:0] product;
        logic signed [31:0] acc, previous;
        always_ff @(posedge clk) begin
            product<=$signed({1'b0,pixel_q})*$signed(word_q[8*l+:8]);
            // Rotate only on valid products. Stalls freeze both partial sums.
            if(state==IDLE || (!POOL2_ADDRESS && state==NEXT_GROUP)) begin
                acc<=0; previous<=0;
            end else if(valid2) begin
                previous<=acc;
                acc<=(POOL2_ADDRESS ? previous : acc)+product;
            end
        end
        // The group stays fixed from ISSUE through WRITE. Prefetch its bias
        // during ISSUE. The final product enters acc on the last DRAIN edge.
        logic signed [31:0] bias_q, value;

        assign values[l]=value;
        always_ff @(posedge clk) begin
            if(state==ISSUE) bias_q<=bias[group_id*LANES+l];
            if(state==BIAS_SUM) begin
                if(POOL2_ADDRESS) value<=group_id==0 ? previous+bias[l] : acc+bias[LANES+l];
                else value<=acc+bias_q;
            end

        end
        for(o=l;o<O;o=o+LANES) begin: neuron
            logic [7:0] feature;
            logic [31:0] score;
            always_ff @(posedge clk) if(state==WRITE && group_id==o/LANES) begin
                score<=value;
                feature<=quant[l];
            end
            assign features[o*8+:8]=feature;
            assign scores[o*32+:32]=score;
        end
    end
    endgenerate
endmodule
