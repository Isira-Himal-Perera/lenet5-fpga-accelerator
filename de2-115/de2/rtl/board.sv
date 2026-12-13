module board(input wire CLOCK_50, KEY0, UART_RXD, output wire UART_TXD);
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
endmodule
