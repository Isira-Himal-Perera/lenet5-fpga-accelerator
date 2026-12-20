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
 always_comb case(addr)
  // BEGIN
  0: rd=32'h10002183; // lw x3,256(zero)
  4: rd=32'hfe018ee3; // beq x3,x0,0
  8: rd=32'h10402083; // lw x1,260(zero)
  12: rd=32'h10802103; // lw x2,264(zero)
  16: rd=32'h10102823; // sw x1,272(zero)
  20: rd=32'h10c02183; // lw x3,268(zero)
  24: rd=32'hfe018ee3; // beq x3,x0,20
  28: rd=32'h10102a23; // sw x1,276(zero)
  32: rd=32'h00108213; // addi x4,x1,1
  36: rd=32'h00220463; // beq x4,x2,44
  40: rd=32'h10402823; // sw x4,272(zero)
  44: rd=32'h11802183; // lw x3,280(zero)
  48: rd=32'hfe018ee3; // beq x3,x0,44
  52: rd=32'h10c02183; // lw x3,268(zero)
  56: rd=32'hfe018ee3; // beq x3,x0,52
  60: rd=32'h10102e23; // sw x1,284(zero)
  64: rd=32'h10c02183; // lw x3,268(zero)
  68: rd=32'hfe018ee3; // beq x3,x0,64
  72: rd=32'h00108093; // addi x1,x1,1
  76: rd=32'hfc2094e3; // bne x1,x2,20
  80: rd=32'h12102023; // sw x1,288(zero)
  84: rd=32'hfa0006e3; // beq x0,x0,0
  // END
  256: rd=run; 260: rd=first; 264: rd=limit; 268: rd=idle; 280: rd=completed;
  default: rd=0;
 endcase
 picorv32 #(.ENABLE_COUNTERS(0),.ENABLE_COUNTERS64(0),.ENABLE_IRQ(0),
 .ENABLE_MUL(0),.ENABLE_DIV(0),.TWO_CYCLE_ALU(1),.TWO_CYCLE_COMPARE(1)) cpu(
 .clk(clk),.resetn(rst_n),.trap(trap),.mem_valid(valid),.mem_ready(1'b1),
 .mem_addr(addr),.mem_wdata(wd),.mem_wstrb(strb),.mem_rdata(rd),
 .irq(32'd0),.pcpi_wr(1'b0),.pcpi_rd(32'd0),.pcpi_wait(1'b0),.pcpi_ready(1'b0));
endmodule
