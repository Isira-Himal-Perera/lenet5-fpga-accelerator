module rv_control(input wire clk,rst_n,run,idle,completed,input wire[16:0] first,limit,output wire fetch,launch,spill,finish_batch,output wire[16:0] slot);
 wire valid,trap;
 wire [31:0] addr,wd;
 wire [3:0] strb;
 logic [31:0] rd;
 wire store=valid && (&strb) && !trap && run;
 assign fetch=store && addr==272;
 assign launch=store && addr==276;
 assign spill=store && addr==284;
 assign finish_batch=store && addr==288;
 assign slot=wd[16:0];
 logic [31:0] rom[0:63];
 initial $readmemh("rom/scheduler.hex",rom);
 always_comb if(addr<256) rd=rom[addr[7:2]];
 else case(addr)
  256: rd=run; 260: rd=first; 264: rd=limit; 268: rd=idle; 280: rd=completed;
  default: rd=0;
 endcase
 picorv32 #(.ENABLE_COUNTERS(0),.ENABLE_COUNTERS64(0),.ENABLE_IRQ(0),
 .ENABLE_MUL(0),.ENABLE_DIV(0),.TWO_CYCLE_ALU(1),.TWO_CYCLE_COMPARE(1)) cpu(
 .clk(clk),.resetn(rst_n),.trap(trap),.mem_valid(valid),.mem_ready(1'b1),
 .mem_addr(addr),.mem_wdata(wd),.mem_wstrb(strb),.mem_rdata(rd),
 .irq(32'd0),.pcpi_wr(1'b0),.pcpi_rd(32'd0),.pcpi_wait(1'b0),.pcpi_ready(1'b0));
endmodule
