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
wire[1:0] ba;
wire run,idle,completed,fetch,launch,spill;
wire [16:0] first,slot;
scheduler supervisor(.*);
wire [31:0] received=b.received,retired=b.retired;
bit prefetched;
wire trap;
stream b(.*);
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
 4: begin if({row,a[9:0]}!=expected_write) $fatal; writes<=writes+1; ram[{row,a[9:0]}]<=dq; if(b.busy) overlap<=1; end
 0: if(a!=13'h222) $fatal;
 5: begin if({row,a[9:0]}!=expected_read) $fatal; if(a[1:0]!=0) $fatal; if(b.busy) prefetched<=1; reads<=reads+1; r1<=1; addr<={row,a[9:0]};  end
 default: ;
 endcase
end
task automatic send(input logic[7:0] v);
 rx=v; rv=1;
 do @(posedge clk); while(!accept);
 @(negedge clk); rv=0;
endtask
initial begin #100000000; $fatal; end
bit held;
integer writes=0;
wire [31:0] base=b.seed_ticket;
wire [24:0] first_word={base[16:0],8'b0};
wire [24:0] expected_write=first_word+writes[24:0];
wire [24:0] expected_read=first_word+{reads[22:0],2'b00};
logic[7:0] prev;
always @(posedge clk) if(rst_n) begin
 if(b.busy && b.fetching && b.target[0]==retired[0]) $fatal;
 if(received-retired>131072 || (held && (!tv || prev!=tx))) $fatal;
 if(received-retired==131072 && accept) $fatal;
 if((b.fetch||b.launch||b.spill) && b.slot!=retired[16:0]) $fatal;
 if(b.spill && tv) $fatal;
 held<=tv&&!tr; prev<=tx;
end
initial begin
 repeat(4) @(negedge clk);
 // Exercise the production full threshold without writing 128 MiB in simulation.
 force b.retired=0;
 force b.received=32'd131072;
 #1; if(accept) $fatal;
 force b.received=32'd131071;
 #1; if(!accept) $fatal;
 release b.received;
 release b.retired;
 repeat(2) @(negedge clk); rst_n=1;
 for(integer k=0;k<40;k++) begin
  if(k==20) begin repeat(50000) @(negedge clk); if(retired-base!=20 || tv) $fatal; end
  $readmemh($sformatf("../../v16/sw/export/input_img_%0d.hex",k%10),pix);
  for(integer i=0;i<1024;i++) begin
   if(i%31==0) repeat(3) @(negedge clk);
   send(pix[i]);
  end
 end
end
initial begin
 wait(received-retired>=16);
 repeat(100) @(negedge clk);
 for(integer k=0;k<40;k++) begin
  $write("ROW ");
  for(integer j=0;j<64;j++) begin
   while(!tv) @(negedge clk);
   if(j%7==0) repeat(9) @(negedge clk);
   $write("%02x",tx); tr=1; @(negedge clk); tr=0;
  end
  $display(""); $fflush();
 end
 repeat(100) @(negedge clk);
 if(tv || received-base!=40 || retired-base!=40 || reads!=2560 || writes!=10240 || !prefetched || !overlap) $fatal;
 $display("PASS 16 queued, all read/write addresses, overlap, ordered drain and restart");
 $finish;
end
endmodule
