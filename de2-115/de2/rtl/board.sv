module board(input wire CLOCK_50, KEY0, UART_RXD, output wire UART_TXD,
             output wire [6:0] HEX0);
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
