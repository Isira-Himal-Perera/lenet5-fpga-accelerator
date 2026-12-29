module core #(parameter OVERLAP=1)(input logic clk,rst_n,wrbank,rdbank,image_we,input logic [9:0] image_addr,
    input logic [7:0] image_data,input logic start,output wire ready,
    output logic done,output logic [3:0] digit,output wire [319:0] logits,
    input logic [10:0] debug_addr,output wire [7:0] debug_data, output wire [255:0] profile);
    localparam integer M_CONV1=5296765;
localparam integer M_CONV2=3483116;
localparam integer M_FC1=5084164;
localparam integer M_FC2=7162803;

    typedef enum logic[3:0] {IDLE,FRAME_RESET,C1,C2,F1,F2,F3,PAIR_REDUCE,FINAL_REDUCE,DECIDE} state_t;
    state_t state;
    logic [7:0] image[0:2047];
    always_ff @(posedge clk) if(image_we) image[{wrbank,image_addr}]<=image_data;
    logic frame_rst_n;
    always_ff @(posedge clk or negedge rst_n)
        if(!rst_n) frame_rst_n<=0;
        else frame_rst_n<=!(state==IDLE && start);
    wire [9:0] a1,a2;
    wire [8:0] a3;
    wire [6:0] a4,a5;
    wire [47:0] p1;
    wire [127:0] p2;
    wire [959:0] f1;
    wire [671:0] f2;
    wire c1done,c2done,f1done,f2done,f3done;
    // V4: a registered ROM replaces runtime division/modulo on the map port.
    // Hold debug_addr for two rising edges before consuming debug_data.
    logic [12:0] map_rom [0:2047];
    logic [12:0] location_q;
    logic [7:0] map_byte_q;
    initial $readmemb("rom/map_addr.bin",map_rom);
    always_ff @(posedge clk) begin
        location_q <= map_rom[debug_addr];
        map_byte_q <= location_q[12] ? p2[location_q[11:8]*8+:8]
                                    : p1[location_q[10:8]*8+:8];
    end
    assign debug_data=map_byte_q;
    wire [9:0] p1addr=state==IDLE ? {2'b0,location_q[7:0]} : a2;
    wire [9:0] p2addr=state==IDLE ? {5'b0,location_q[4:0]} : {5'b0,a3[4:0]};
    wire [9:0] p1_available,p2_available;
    wire feed_second=state==C2 || (OVERLAP && state==C1 && a2<p1_available);
    conv_stage #(.M(M_CONV1),.WF("rom/conv1_rows.hex"),.BF("rom/conv1_bias8.hex"))
        first(clk,frame_rst_n,state==C1,a1,image[{rdbank,a1}],p1addr,p1,p1_available,c1done);
    conv_stage #(.C(6),.F(16),.W(14),.M(M_CONV2),.WF("../sw/export/conv2_weights.hex"),
        .BF("../sw/export/conv2_bias.hex"))
        second(clk,frame_rst_n,feed_second,a2,p1,p2addr,p2,p2_available,c2done);
    dense #(.POOL2_ADDRESS(1),.LANES(60),.M(M_FC1)) fc1_engine(clk,rst_n,state==FRAME_RESET,a3,p2[a3[8:5]*8+:8],f1,,f1done, {5'b0,a3[4:0]} < p2_available);
    dense #(.N(120),.O(84),.LANES(28),.M(M_FC2),.WF("rom/fc2.hex"),.BF("../sw/export/fc2_bias.hex"))
        fc2_engine(clk,rst_n,f1done,a4,f1[a4*8+:8],f2,,f2done,1'b1);
    dense #(.N(84),.O(10),.LANES(10),.M(0),.WF("rom/fc3.hex"),.BF("../sw/export/fc3_bias.hex"))
        fc3_engine(clk,rst_n,f2done,a5,f2[a5*8+:8],,logits,f3done,1'b1);
    // Timestamps relative to launch, sampled on the first eligible edge.
    // Conv1/2 include pooling. FC1 starts when its first operands are available.
    logic [31:0] tick,c1_end,c2_begin,c2_end,f1_begin,f1_end,f2_end,f3_end;
    assign profile={f3_end,f2_end,f1_end,f1_begin,c2_end,c2_begin,c1_end,32'd2};
    always_ff @(posedge clk or negedge rst_n) begin
        if(!rst_n || start) begin
            tick<=1; c1_end<=0; c2_begin<=0; c2_end<=0;
            f1_begin<=0; f1_end<=0; f2_end<=0; f3_end<=0;
        end else if(state!=IDLE) begin
            tick<=tick+1'b1;
            if(state==C1 && c1done) c1_end<=tick;
            if(feed_second && c2_begin==0) c2_begin<=tick;
            if(state==C2 && c2done) c2_end<=tick;
            if((state==C1 || state==C2 || state==F1) && p2_available!=0 && f1_begin==0)
                f1_begin<=tick;
            if(f1done) f1_end<=tick;
            if(f2done) f2_end<=tick;
            if(f3done) f3_end<=tick;
        end
    end
    wire [3:0] winner;
    argmax10 ranking(clk,logits,winner);
    assign ready=state==IDLE;
    always_ff @(posedge clk or negedge rst_n)
        if(!rst_n) begin state<=IDLE; digit<=0; done<=0; end
        else begin
            done<=0;
            case(state)
                IDLE: if(start) state<=FRAME_RESET;
                FRAME_RESET: state<=C1;
                C1: if(c1done) state<=C2;
                C2: if(c2done) state<=F1;
                F1: if(f1done) state<=F2;
                F2: if(f2done) state<=F3;
                F3: if(f3done) state<=PAIR_REDUCE;
                PAIR_REDUCE: state<=FINAL_REDUCE;
                FINAL_REDUCE: state<=DECIDE;
                DECIDE: begin digit<=winner; done<=1; state<=IDLE; end
                default: state<=IDLE;
            endcase
        end
endmodule

// Inputs stable at f3done. Three registered levels, then a final
// comparison captured by digit. Prefer the lower index for ties.
module argmax10(input wire clk,input wire [319:0] scores,output wire [3:0] winner);
    function automatic [35:0] best(input [35:0] a,input [35:0] b);
        best = $signed(a[35:4]) >= $signed(b[35:4]) ? a : b;
    endfunction
    logic [35:0] pairs[0:4], quarters[0:2], halves[0:1];
    integer i;
    always_ff @(posedge clk) begin
        for(i=0;i<5;i=i+1)
            pairs[i]<=best({scores[i*64+:32],i[2:0],1'b0},
                           {scores[i*64+32+:32],i[2:0],1'b1});
        quarters[0]<=best(pairs[0],pairs[1]);
        quarters[1]<=best(pairs[2],pairs[3]);
        quarters[2]<=pairs[4];
        halves[0]<=best(quarters[0],quarters[1]);
        halves[1]<=quarters[2];
    end
    wire [35:0] result=best(halves[0],halves[1]);
    assign winner=result[3:0];
endmodule
