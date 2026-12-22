module ln12_display(
    input wire clk,
    input wire rst_n,
    input wire start,
    input wire ready,
    input wire done,
    input wire [3:0] digit,
    output wire [6:0] HEX0,
    output wire [6:0] HEX4,
    output wire [6:0] HEX5,
    output wire [6:0] HEX6,
    output wire [6:0] HEX7);
    prediction_display display0(clk,rst_n,done,digit,HEX0);
    // Count busy edges, excluding the UART completion sampling edge.
    wire [15:0] elapsed;
    wire overflow;
    decimal_timer timer(clk,rst_n,start,!ready,elapsed,overflow);
    wire [15:0] shown=overflow ? 16'hffff : elapsed;
    prediction_display units(clk,rst_n,done,shown[3:0],HEX4);
    prediction_display tens(clk,rst_n,done,shown[7:4],HEX5);
    prediction_display hundreds(clk,rst_n,done,shown[11:8],HEX6);
    prediction_display thousands(clk,rst_n,done,shown[15:12],HEX7);
endmodule

module decimal_timer(input wire clk,rst_n,start,busy,
                     output logic [15:0] count, output logic overflow);
    wire [4:0] carry;
    assign carry[0]=busy;
    genvar i;
    generate
    for(i=0;i<4;i=i+1) begin: decimal_place
        wire nine=count[i*4+:4]==4'd9;
        assign carry[i+1]=carry[i] && nine;
        always_ff @(posedge clk or negedge rst_n)
            if(!rst_n) count[i*4+:4]<=0;
            else if(start) count[i*4+:4]<=0;
            else if(carry[i]) count[i*4+:4]<=nine ? 4'd0 : count[i*4+:4]+4'd1;
    end
    endgenerate
    always_ff @(posedge clk or negedge rst_n)
        if(!rst_n) overflow<=0;
        else if(start) overflow<=0;
        else if(carry[4]) overflow<=1;
endmodule

// Active low, segments g..a. Only a completed classification updates the display.
module prediction_display(input wire clk, rst_n, valid, input wire [3:0] digit,
                          output logic [6:0] segments);
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) segments <= 7'b0111111; // dash
        else if (valid) begin
            case (digit)
                4'd0: segments <= 7'h40;
                4'd1: segments <= 7'h79;
                4'd2: segments <= 7'h24;
                4'd3: segments <= 7'h30;
                4'd4: segments <= 7'h19;
                4'd5: segments <= 7'h12;
                4'd6: segments <= 7'h02;
                4'd7: segments <= 7'h78;
                4'd8: segments <= 7'h00;
                4'd9: segments <= 7'h10;
                default: segments <= 7'b1111111;
            endcase
        end
    end
endmodule
