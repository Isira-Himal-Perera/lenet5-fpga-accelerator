`timescale 1ns/1ps
module link_tb;
bit clk,rst_n;
always #10 clk=~clk;
wire [12:0] a;
wire [31:0] dq;
wire [2:0] cmd;
wire [1:0] ba;
wire [6:0] hex0;
wire[19:0] sa; wire [15:0] sd; wire ce,oe,we; logic [15:0] archive[0:1048575]; integer nw=0;
assign sd=(!ce && !oe)?archive[sa]:16'bz;
always @(negedge clk) if(!we) begin if(ce||!oe) $fatal; archive[sa]<=sd; end
always @(posedge clk) if(cmd==4) nw<=nw+1;
board dut(.SRAM_ADDR(sa),.SRAM_DQ(sd),.SRAM_WE_N(we),.SRAM_OE_N(oe),.SRAM_CE_N(ce),.CLOCK_50(clk),.KEY0(rst_n),.DRAM_ADDR(a),.DRAM_DQ(dq),.DRAM_BA(ba),
 .DRAM_RAS_N(cmd[2]),.DRAM_CAS_N(cmd[1]),.DRAM_WE_N(cmd[0]),.HEX0(hex0));
wire trap=dut.trap;
logic[31:0] ram[0:33554431],q;
logic[12:0] rows[0:3]; logic[3:0] opened=0; wire [14:0] row={ba,rows[ba]};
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
 1: begin if(|opened) $fatal; refresh<=refresh+1; age<=0; end
 3: begin if(opened[ba]) $fatal; rows[ba]<=a; opened[ba]<=1; end
 4: begin if(!opened[ba]) $fatal; opened[ba]<=0; ram[{row,a[9:0]}]<=dq; if(dut.engine.busy) overlap<=1; end
 0: if(a!=13'h222) $fatal;
 5: begin if(!opened[ba]) $fatal; opened[ba]<=0; if(a[1:0]!=0) $fatal;  reads<=reads+1; r1<=1; addr<={row,a[9:0]};  end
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
integer launches=0;
logic [3:0] last_state=0;
always @(posedge clk) if(launches==1 && dut.engine.cnn.state!=last_state) begin
 last_state<=dut.engine.cnn.state;
 $display("STATE %0d at %0d",dut.engine.cnn.state,t-tl);
end
integer t=0,t0,tl;
always @(posedge clk) begin
 t<=t+1;
 if(dut.engine.pending && dut.engine.ack && &dut.engine.wp) t0<=t;
 if(dut.start) tl<=t;
 if(dut.start && launches==202) $display("DIRECT write ack to launch=%0d",t-t0);
 if(dut.engine.row_valid && dut.engine.busy && dut.engine.received[0]==dut.engine.retired[0]) $fatal;
 if(dut.done && launches==1) $display("V17.7 load to launch=%0d, inference=%0d, total=%0d",tl-t0,t-tl,t-t0);
end
always @(posedge clk) if(dut.start) begin
 if(dut.engine.retired==0) $display("FIRST_LAUNCH %0d",dut.engine.ticks);
 launches<=launches+1;
end
task automatic collect(input integer size);
  wait(dut.tv);
  $write("ROW ");
  for(integer i=0;i<size;i+=30) begin
   integer len;
   len=size-i>30?30:size-i;
   request(1,len);
   for(integer j=len-1;j>=0;j--) $write("%02x",dut.serial.probe_word[j*8+:8]);
  end
  $display("");
endtask
task automatic batch(input integer n,input bit replay,wide,live);
 integer before_w,base,size;
 before_w=nw; base=launches;
 payload=0;
 payload[239:216]={n[7:0],n[15:8],replay,live,wide,3'b0,n[17:16]};
 request(0,3);
 if(!replay) for(integer k=0;k<n;k++) begin
  $readmemh($sformatf("../../v16/sw/export/input_img_%0d.hex",k%10),pix);
  for(integer i=0;i<1024;i+=30) begin
   payload=0;
   for(integer j=0;j<30 && i+j<1024;j++) payload[239-j*8-:8]=pix[i+j];
   request(0,i==1020?4:30);
  end
  if(live && k>=1) collect(64);
 end
 if(!live) begin
  wait(dut.tv);
  if(launches-base!=n || nw-before_w!=(replay?0:256*n)) $fatal;
  $display("DRAIN %0d",dut.engine.ticks);
 end
 size=wide||live?64:16;
 for(integer k=0;k<(live?1:n);k++) begin
  collect(size);
 end
 if(launches-base!=n || dut.tv) $fatal;
endtask
initial begin
 dut.serial.stimulus=0; tag=0;
 repeat(5) @(negedge clk); rst_n=1; repeat(10) @(negedge clk);
 batch(1,0,1,0); batch(1,1,1,0);
 batch(40,0,1,0); batch(40,1,1,0); batch(40,1,0,0);
 batch(40,0,0,1); batch(40,1,1,0);
 batch(1,0,0,1);
 if(!overlap || reads!=162*64) $fatal;
 payload=0; payload[239:216]=24'h020080; request(0,3);
 if(dut.engine.accept || dut.run) $fatal;
 $display("PASS replay without writes, SRAM drain, streaming and count rejection");
 $finish;
end
endmodule
