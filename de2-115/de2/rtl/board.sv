module board(input wire CLOCK_50, KEY0, UART_RXD, output wire UART_TXD,
             output wire [6:0] HEX0, HEX4, HEX5, HEX6, HEX7);
    logic [1:0] reset_sync;
    always_ff @(posedge CLOCK_50 or negedge KEY0)
        if(!KEY0) reset_sync<=0;
        else reset_sync<={reset_sync[0],1'b1};
    wire rst_n=reset_sync[1];
    wire [7:0] rx,tx,pixel,debug_data;
    wire rv,tv,tr,we,start,ready,done;
    wire [9:0] addr;
    wire [10:0] debug_addr;
    wire [3:0] digit;
    wire [319:0] scores;
    uart_8n1 serial(CLOCK_50,rst_n,UART_RXD,UART_TXD,rx,rv,tx,tv,tr);
    lenet_io_bridge bridge(CLOCK_50,rst_n,rx,rv,tx,tv,tr,we,addr,pixel,start,
        ready,done,digit,scores,debug_addr,debug_data);
    core accelerator(CLOCK_50,rst_n,we,addr,pixel,start,ready,done,digit,
        scores,debug_addr,debug_data);
    prediction_display display0(CLOCK_50,rst_n,done,digit,HEX0);
    // Count busy edges, excluding the UART completion sampling edge.
    wire [15:0] elapsed;
    wire overflow;
    decimal_timer timer(CLOCK_50,rst_n,start,!ready,elapsed,overflow);
    wire [15:0] shown=overflow ? 16'hffff : elapsed;
    prediction_display units(CLOCK_50,rst_n,done,shown[3:0],HEX4);
    prediction_display tens(CLOCK_50,rst_n,done,shown[7:4],HEX5);
    prediction_display hundreds(CLOCK_50,rst_n,done,shown[11:8],HEX6);
    prediction_display thousands(CLOCK_50,rst_n,done,shown[15:12],HEX7);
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
