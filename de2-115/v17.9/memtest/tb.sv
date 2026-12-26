`timescale 1ns/1ps
module tb;
 bit clk,key;
 always #10 clk=~clk;
 wire [31:0] dq;
 wire [15:0] sd;
 wire [6:0] status;
 checkmem #(.DW(13),.SW(10)) dut(.CLOCK_50(clk),.KEY0(key),.DRAM_DQ(dq),.SRAM_DQ(sd),.HEX0(status));
 wire [2:0] cmd=dut.cmd;
 wire [1:0] bank=dut.DRAM_BA;
 wire [12:0] a=dut.DRAM_ADDR;
 logic [12:0] rows[0:3];
 logic [31:0] ram[0:8191],q;
 logic [15:0] scratch[0:1023];
 logic [12:0] addr;
 wire [24:0] index={rows[bank],a[9:2],bank,a[1:0]};
 bit r1,r2,drive;
 bit [3:0] opened;
 bit [1:0] left;
 integer age,refs,writes,reads,sw,sr;
 bit fd,fs;
 assign dq=drive?q:32'bz;
 assign sd=!dut.SRAM_OE_N?scratch[dut.SRAM_ADDR[9:0]] ^ {15'b0,fs && dut.SRAM_ADDR==7}:16'bz;
 always @(negedge clk) begin
   if(!dut.SRAM_WE_N) begin
     if(dut.SRAM_CE_N || !dut.SRAM_OE_N) $fatal;
     scratch[dut.SRAM_ADDR[9:0]]<=sd; sw<=sw+1;
   end
   if(!dut.SRAM_OE_N) sr<=sr+1;
   drive<=r2; r2<=r1; r1<=0;
   if(r2 || left!=0) begin
     if(r2 && left!=0) $fatal;
     drive<=1; q<=ram[addr] ^ {31'b0,fd && addr==4097};
     left<=r2?3:left-1'b1; addr<=addr+1'b1;
   end
   if(refs>1) age<=age+1;
   if(age>380) $fatal;
   if(key) case(cmd)
    1: begin if(|opened || drive) $fatal; refs<=refs+1; age<=0; end
    3: begin if(opened[bank]) $fatal; opened[bank]<=1; rows[bank]<=a; end
    4: begin
      if(!opened[bank] || {7'd0,index}!=(writes%8192) || drive || !a[10]) $fatal;
      ram[index[12:0]]<=dq; opened[bank]<=0; writes<=writes+1;
    end
    5: begin
      if(!opened[bank] || {7'd0,index}!=((reads*4)%8192) || !a[10]) $fatal;
      addr<=index[12:0]; r1<=1; opened[bank]<=0; reads<=reads+1;
    end
    default: ;
   endcase
 end
 initial begin
   fd=$test$plusargs("dram"); fs=$test$plusargs("sram");
   repeat(5) @(negedge clk); key=1;
   if($test$plusargs("timeout")) begin
     force dut.memory.delay_count=14'd10;
     repeat(66000) @(negedge clk);
     if(status!=7'h07) $fatal;
     $display("PASS missing acknowledgement timeout");
     $finish; @(posedge clk);
   end
   repeat(400000) begin
    @(negedge clk);
    if(status==7'h0c || status==7'h0e) begin
      if(writes!=16384 || reads!=4096 || sw!=4096 || sr!=8192 ||
         dut.bad_d!=fd || dut.bad_s!=fs || dut.errors!=(2*fd+2*fs) ||
         (status==7'h0c)!=( !fd && !fs)) $fatal;
      $display("PASS dram_fault=%d sram_fault=%d detected=%d",fd,fs,dut.errors);
      $finish; break;
    end
   end
   if(status!=7'h0c && status!=7'h0e) $fatal;
 end
endmodule
