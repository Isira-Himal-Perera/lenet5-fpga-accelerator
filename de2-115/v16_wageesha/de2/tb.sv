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
memory_model dram_sim(clk,rst_n,a,ba,cmd,dq,1'b0);
bit overlap;
always @(negedge clk) begin
 if(supervisor.trap || b.state==15) $fatal;
 if(cmd==5 && b.busy) overlap<=1;
 if(b.busy && b.state==8 && b.frame[0]==b.active) $fatal;
end
task automatic send(input logic[7:0] v);
 rx=v; rv=1;
 do @(posedge clk); while(!accept);
 @(negedge clk); rv=0;
endtask
initial begin #100000000; $fatal; end
string path;
integer fd;
bit full;
initial begin
 full=$value$plusargs("mnist=%s",path);
 if(full) begin fd=$fopen(path,"rb"); if(fd==0) $fatal; end
 repeat(4) @(negedge clk); rst_n=1;
 for(integer z=full?1:0;z<(full?2:4);z++) begin
  integer n,base;
  n=full?100:z==0?1:33; base=z==0?0:z==1?32760:99967;
  send(n);send(0);send(z==3?128:z==0?64:0);
  send(base);send(base>>8);send(base>>16);
  for(integer k=0;k<n;k++) begin
   // Last two tests use a reversed, non-slot-aligned scatter list.
   integer src;
   src=z>=2 ? 16+(n-1-k)*2048 : (base+k)*1024;
   send(src);send(src>>8);send(src>>16);send(src>>24);
   if(z!=3) begin
   if(full) begin if($fread(pix,fd)!=1024) $fatal; end
   else $readmemh($sformatf("../sw/export/input_img_%0d.hex",k%10),pix);
   for(integer i=0;i<1024;i++) send(pix[i]);
   end
  end
  for(integer k=0;k<n;k++) begin
   while(!tv) @(negedge clk);
   $write("ROW ");
   for(integer j=0;j<96;j++) begin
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
 if(!overlap) $fatal;
 $finish;
end
endmodule
