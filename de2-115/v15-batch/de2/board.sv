module board(input wire CLOCK_50,KEY0,output wire[6:0] HEX0,HEX4,HEX5,HEX6,HEX7,
output wire[12:0] DRAM_ADDR,inout wire[31:0] DRAM_DQ,output wire[1:0] DRAM_BA,
output wire[3:0] DRAM_DQM,output wire DRAM_CLK,DRAM_CKE,DRAM_CS_N,DRAM_RAS_N,DRAM_CAS_N,DRAM_WE_N);
wire clk,rst_n,rv,accept,tv,tr,start,ready,done;
wire[3:0] digit;
wire[7:0] rx,tx;
assign DRAM_CLK=~clk;
assign DRAM_CKE=1;
assign DRAM_CS_N=0;

assign DRAM_DQM=0;
`ifdef PLATFORM
lenet_v15 system0(.inputs_clock50(CLOCK_50),.inputs_key0(KEY0),.displays_hex0(HEX0),.displays_hex4(HEX4),.displays_hex5(HEX5),.displays_hex6(HEX6),.displays_hex7(HEX7),.mem_a(DRAM_ADDR),.mem_ba(DRAM_BA),.mem_dq(DRAM_DQ),.mem_cmd({DRAM_RAS_N,DRAM_CAS_N,DRAM_WE_N}));
assign clk=CLOCK_50;
`else
wire run,idle,completed,fetch,launch,spill,finish_batch; wire[16:0] first,limit,slot;
rv_control supervisor(.*);
ln12_clock timing(clk,rst_n,CLOCK_50,KEY0);
jtag_link serial(clk,rst_n,accept,rx,rv,tx,tv,tr);
batch engine(clk,rst_n,rx,rv,accept,tx,tv,tr,DRAM_ADDR,DRAM_DQ,
 {DRAM_RAS_N,DRAM_CAS_N,DRAM_WE_N},DRAM_BA,start,ready,done,digit,run,idle,completed,first,limit,fetch,launch,spill,finish_batch,slot);
ln12_display display(clk,rst_n,start,ready,done,digit,HEX0,HEX4,HEX5,HEX6,HEX7);
`endif
endmodule
