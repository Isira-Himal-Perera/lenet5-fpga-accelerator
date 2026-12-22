`timescale 1ns/1ps
module tb;
bit clk,rst_n,rv,tr;
always #10 clk=~clk;
logic[7:0] rx,pix[0:1023];
wire[7:0] tx;
wire accept,tv,start,ready,done;
wire[3:0] digit;
wire[12:0] a;
wire[31:0] dq;
wire[2:0] cmd;
 wire[1:0] ba; wire run,idle,completed,fetch,launch,spill,finish_batch; wire[16:0] first,limit,slot; rv_control supervisor(.*); batch b(.*);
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
 if(age>380 || supervisor.trap) $fatal;
 case(cmd)
 1: begin refresh<=refresh+1; age<=0; end
 3: row<={ba,a};
 4: ram[{row,a[9:0]}]<=dq;
 0: if(a!=13'h222) $fatal;
 5: begin if(a[1:0]!=0) $fatal; reads<=reads+1; r1<=1; addr<={row,a[9:0]}; if(b.busy) overlap<=1; end
 default: ;
 endcase
end
task automatic send(input logic[7:0] v);
 rx=v; rv=1;
 do @(posedge clk); while(!accept);
 @(negedge clk); rv=0;
endtask
initial begin #100000000; $fatal; end
initial begin
 repeat(4) @(negedge clk); rst_n=1;
 for(integer z=0;z<4;z++) begin
  integer n,base;
  n=z==0?1:33; base=z==0?0:z==1?32760:99967;
  send(n);send(0);send(z==3?128:z==0?64:0);
  send(base);send(base>>8);send(base>>16);
  if(z!=3) for(integer k=0;k<n;k++) begin
   $readmemh($sformatf("../sw/export/input_img_%0d.hex",k%10),pix);
   for(integer i=0;i<1024;i++) send(pix[i]);
  end
  for(integer k=0;k<n;k++) begin
   while(!tv) @(negedge clk);
   $write("ROW ");
   for(integer j=0;j<64;j++) begin
    while(!tv) @(negedge clk);
    $write("%02x",tx); tr=1; @(negedge clk); tr=0; @(negedge clk);
   end
   $display("");
  end
  if(z==0) begin
   $write("MAP ");
   repeat(1576) begin while(!tv) @(negedge clk); $write("%02x",tx); tr=1; @(negedge clk); tr=0; end
   $display("");
  end
 end
 if(reads!=6800) $fatal; if(!overlap) $fatal;
 $finish;
end
endmodule
