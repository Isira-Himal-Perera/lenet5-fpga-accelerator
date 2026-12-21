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
bit r1,r2,drive,overlap;
// Exercise delayed SDRAM returns on V16. Keep the comparative workload
// identical to the original ideal-memory benchmark for both versions.
`ifdef LATENCY_BENCH
assign dq=drive?q:32'bz;
`else
assign #7.5 dq=drive?q:32'bz;
`endif
integer refresh=0,age=0;
always @(negedge clk) begin
 drive<=r2; r2<=r1; r1<=0;
 if(r2) q<=ram[addr];
 if(refresh>1) age<=age+1;
 if(age>380 || supervisor.trap) $fatal;
 case(cmd)
 1: begin refresh<=refresh+1; age<=0; end
 3: row<={ba,a};
 4: ram[{row,a[9:0]}]<=dq;
 5: begin r1<=1; addr<={row,a[9:0]}; if(b.busy) overlap<=1; end
 default: ;
 endcase
end
task automatic send(input logic[7:0] v);
 rx=v; rv=1;
 do @(posedge clk); while(!accept);
 @(negedge clk); rv=0;
endtask
`ifdef LATENCY_BENCH
`include "bench.svh"
`else
// Trace retired data only. Testbench observation adds no hardware.
integer logfd,tracefd,frame_ix=0;
// Read each actual pool bank after all writes, independent of debug mode.
wire [1567:0] pool1_bank[0:5];
wire [199:0] pool2_bank[0:15];
generate
 for(genvar c=0;c<6;c++) begin: inspect1
  for(genvar i=0;i<196;i++) assign pool1_bank[c][8*i+:8]=b.cnn.first.bank[c].mem[i];
 end
 for(genvar c=0;c<16;c++) begin: inspect2
  for(genvar i=0;i<25;i++) assign pool2_bank[c][8*i+:8]=b.cnn.second.bank[c].mem[i];
 end
endgenerate
initial begin
 logfd=$fopen("capture","w");
 tracefd=$fopen("layers.log","w");
end
always @(posedge clk) begin
 if(start) $fdisplay(tracefd,"S %0d",slot);
 if(b.busy && b.cnn.first.valid[0])
  $fdisplay(tracefd,"A %h%h%h%h%h%h",b.cnn.first.pixel[5],b.cnn.first.pixel[4],
   b.cnn.first.pixel[3],b.cnn.first.pixel[2],b.cnn.first.pixel[1],b.cnn.first.pixel[0]);
 if(b.busy && b.cnn.second.valid[0])
  $fdisplay(tracefd,"B %h %h",b.cnn.second.filter[0],b.cnn.second.pixel[0]);
 if(b.busy && b.cnn.f1done) $fdisplay(tracefd,"C %h %0d",b.cnn.f1,b.cycles);
 if(b.busy && b.cnn.f2done) $fdisplay(tracefd,"D %h %0d",b.cnn.f2,b.cycles);
 if(done) begin
  for(integer c=0;c<6;c++) $fdisplay(tracefd,"P %h",pool1_bank[c]);
  for(integer c=0;c<16;c++) $fdisplay(tracefd,"Q %h",pool2_bank[c]);
  $fdisplay(tracefd,"E %0d",b.cycles);
  frame_ix<=frame_ix+1;
 end
end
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
   $fwrite(logfd,"ROW ");
   for(integer j=0;j<64;j++) begin
    while(!tv) @(negedge clk);
    $fwrite(logfd,"%02x",tx); tr=1; @(negedge clk); tr=0; @(negedge clk);
   end
   $fdisplay(logfd,"");
  end
  if(z==0) begin
   $fwrite(logfd,"MAP ");
   repeat(1576) begin while(!tv) @(negedge clk); $fwrite(logfd,"%02x",tx); tr=1; @(negedge clk); tr=0; end
   $fdisplay(logfd,"");
  end
 end
 if(!overlap || frame_ix!=100) $fatal;
 $fclose(logfd); $fclose(tracefd);
 $display("PASS integrated 100 frames");
 $finish;
end
`endif
endmodule
