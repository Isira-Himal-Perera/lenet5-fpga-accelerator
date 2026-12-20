module ln12_cnn(
    input wire clk,
    input wire rst_n,
    input wire image_we,
    input wire [9:0] image_addr,
    input wire [7:0] image_data,
    input wire start,
    output wire ready,
    output wire done,
    output wire [3:0] digit,
    output wire [319:0] logits,
    input wire [10:0] debug_addr,
    output wire [7:0] debug_data,
    output wire stat_start,
    output wire stat_ready,
    output wire stat_done,
    output wire [3:0] stat_digit);
    core accelerator(clk,rst_n,image_we,image_addr,image_data,start,ready,done,digit,logits,debug_addr,debug_data);
    assign stat_start=start;
    assign stat_ready=ready;
    assign stat_done=done;
    assign stat_digit=digit;
endmodule
