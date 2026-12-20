module rv_control(input wire clk,rst_n,request,completed,output wire grant);
 wire valid,trap;
 wire [31:0] addr,wd;
 wire [3:0] strb;
 logic [31:0] rd;
 logic pending;
 wire store=valid && (&strb) && addr==32'h100 && !trap;
 assign grant=store && wd[0] && request && !pending;
 always_ff @(posedge clk or negedge rst_n)
   if(!rst_n) pending<=0;
   else if(completed) pending<=1;
   else if(store && wd[1]) pending<=0;
 // Firmware ROM, byte addresses. All loads/stores complete in one bus cycle.
 always_comb case(addr)
  0: rd=32'h10002083; // lw x1,256(x0)
  4: rd=32'h0010f093; // andi x1,x1,1
  8: rd=32'hfe008ce3; // beq x1,x0,0 (target address)
  12: rd=32'h10102023; // sw x1,256(x0) launch
  16: rd=32'h10002083; // poll completion
  20: rd=32'h0020f093; // andi x1,x1,2
  24: rd=32'hfe008ce3; // beq x1,x0,16
  28: rd=32'h10102023; // acknowledge
  32: rd=32'hfe1ff06f; // jal x0,0 (target address)
  256: rd={30'd0,pending,request};
  default: rd=0;
 endcase
 picorv32 #(.ENABLE_COUNTERS(0),.ENABLE_COUNTERS64(0),.ENABLE_IRQ(0),
 .ENABLE_MUL(0),.ENABLE_DIV(0),.TWO_CYCLE_ALU(1),.TWO_CYCLE_COMPARE(1)) cpu(
 .clk(clk),.resetn(rst_n),.trap(trap),.mem_valid(valid),.mem_ready(1'b1),
 .mem_addr(addr),.mem_wdata(wd),.mem_wstrb(strb),.mem_rdata(rd),
 .irq(32'd0),.pcpi_wr(1'b0),.pcpi_rd(32'd0),.pcpi_wait(1'b0),.pcpi_ready(1'b0));
endmodule
