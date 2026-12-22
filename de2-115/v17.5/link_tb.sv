`timescale 1ns/1ps
module link_tb;
bit clk,rst_n;
always #10 clk=~clk;
wire [12:0] a;
wire [31:0] dq;
wire [2:0] cmd;
wire [1:0] ba;
wire [6:0] hex0;
board dut(.CLOCK_50(clk),.KEY0(rst_n),.DRAM_ADDR(a),.DRAM_DQ(dq),.DRAM_BA(ba),
 .DRAM_RAS_N(cmd[2]),.DRAM_CAS_N(cmd[1]),.DRAM_WE_N(cmd[0]),.HEX0(hex0));
wire trap=dut.trap;
logic[31:0] ram[0:33554431],q;
logic[14:0] row;
logic[24:0] addr;
logic[1:0] remaining;
integer reads=0;
bit r1,r2,drive,overlap;
assign dq=drive?q:32'bz;
integer refresh=0,age=0;
always @(negedge clk) begin
 drive<=r2; r2<=r1; r1<=0;
 if(r2) begin q<=ram[addr]; remaining<=3; addr<=addr+1; end
 else if(remaining!=0) begin drive<=1; q<=ram[addr]; addr<=addr+1; remaining<=remaining-1; end
 if(refresh>1) age<=age+1;
 if(age>380 || trap) $fatal;
 case(cmd)
 1: begin refresh<=refresh+1; age<=0; end
 3: row<={ba,a};
 4: begin ram[{row,a[9:0]}]<=dq; if(dut.engine.busy) overlap<=1; end
 0: if(a!=13'h222) $fatal;
 5: begin if(a[1:0]!=0) $fatal;  reads<=reads+1; r1<=1; addr<={row,a[9:0]};  end
 default: ;
 endcase
end
logic [7:0] pix[0:1023],tag;
logic [239:0] payload;
task automatic request(input bit reading,input integer n);
 tag=tag==255?1:tag+1'b1;
 dut.serial.stimulus={tag,reading,n[6:0],payload};
 do @(negedge clk); while(dut.serial.probe_word[255:240]!={8'ha5,tag});
 repeat(3) @(negedge clk);
endtask
initial begin #100000000; $fatal; end
integer displayed=0;
always @(posedge clk) if(dut.done) displayed<=displayed+1;
initial begin
 dut.serial.stimulus=0; tag=0;
 repeat(5) @(negedge clk); rst_n=1;
 repeat(10) @(negedge clk);
 // Upload all 40 frames before draining the mailbox.
 for(integer k=0;k<79;k++) begin
  if(k<40) begin
   $readmemh($sformatf("../../v16/sw/export/input_img_%0d.hex",k%10),pix);
   for(integer i=0;i<1024;i+=30) begin
    payload=0;
    for(integer j=0;j<30 && i+j<1024;j++) payload[239-j*8-:8]=pix[i+j];
    request(0,i==1020?4:30);
   end
  end
  if(k==39 && dut.engine.depth<38) $fatal;
  if(k>=39) begin
   $write("ROW ");
   for(integer i=0;i<3;i++) begin
    request(1,i==2?4:30);
    for(integer j=(i==2?3:29);j>=0;j--) $write("%02x",dut.serial.probe_word[j*8+:8]);
   end
   $display("");
  end
 end
 if(displayed!=40 || hex0!=7'h10 || reads!=2560 || dut.tv) $fatal;
 $display("PASS mailbox sequence wrap, 40 completions, final HEX0=9");
 $finish;
end
endmodule
