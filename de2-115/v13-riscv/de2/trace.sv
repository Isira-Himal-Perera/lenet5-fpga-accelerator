module trace_tb;
bit clk,rst,rv,tr; logic[7:0] rx,tx,pix,data[0:1023],dbg; wire tv,we,start,ready,done;wire[9:0] addr;wire[3:0] digit;wire[319:0] logits;wire[10:0] da;
wire request,grant,completed; rv_control supervisor(clk,rst,request,completed,grant);
lenet_io_bridge b(clk,rst,rx,rv,tx,tv,tr,we,addr,pix,start,ready,done,digit,logits,da,dbg,request,grant,completed);
core c(clk,rst,we,addr,pix,start,ready,done,digit,logits,da,dbg);
integer starts=0,acks=0,waits=0;
task automatic tick(input integer v);
rv=v>=0;rx=v;#5;
if(rst)$display("%0d %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d",b.state,c.state,c.fc1_engine.state,c.fc2_engine.state,c.fc3_engine.state,c.first.consumed,c.p1_available,c.second.consumed,c.p2_available,c.fc1_engine.weight_addr,c.fc2_engine.weight_addr,c.fc3_engine.weight_addr,c.first.feed,c.second.feed,c.fc1_engine.issue,c.fc2_engine.issue,c.fc3_engine.issue,we,addr,da,done,digit,tv,tx,tr,b.cycles,v,pix);
if(rst && supervisor.trap) $fatal(1,"CPU trap");
if(start) starts++;
if(request && !grant) waits++;
if(supervisor.store && supervisor.wd[1]) acks++;
clk=1;#5;clk=0;
endtask
integer i,j;
initial begin
$readmemh("../sw/export/input_img_0.hex",data);
for(integer k=0;k<2;k++)begin
if(k==0) begin rst=0;tick(-1);rst=1;end waits=0;tr=1;tick(73);tick(k?90:77);
i=0;while(i<1024)begin
if(k && data[i]==0)begin j=i;while(i<1024 && data[i]==0 && i-j<256)i++;tick(0);tick(i-j-1);repeat(i-j)tick(-1);end
else begin tick(data[i]);i++;end end
while(!tv)tick(-1);
if(logits!==320'h0000041dffffde3400008f72ffff1ca2ffffdf87ffffc12400000d30000006c6fffff3b1ffffac7c || digit!==7 || b.cycles!==3442 || starts!=k+1) $fatal(1,"Inference failed");
$display("RESULT wait=%0d",waits);
$display("RESULT %d %d %h",digit,b.cycles,logits);
if(k)begin tr=0;repeat(5)tick(-1);tr=1;end
repeat(47)tick(-1);tick(70);repeat(4728)tick(-1);tick(-1);
end if(acks!=2 || supervisor.pending) $fatal(1,"Missing ack"); $display("PASS"); $finish;end
initial #300000 $fatal;
endmodule
