module ln12_clock(
    output wire clk,
    output wire rst_n,
    input wire CLOCK_50,
    input wire KEY0);
    logic [1:0] reset_sync;
    always_ff @(posedge CLOCK_50 or negedge KEY0)
        if(!KEY0) reset_sync<=0;
        else reset_sync<={reset_sync[0],1'b1};
    assign rst_n=reset_sync[1];
    assign clk=CLOCK_50;
endmodule
