// Functional BL4 SDRAM model, no board delays.
module memory_model(input wire clk,input wire rst_n,input wire[12:0] a,input wire[1:0] ba,
 input wire[2:0] cmd,inout wire[31:0] dq,input wire fault);
 logic[31:0] ram[0:33554431],q;
 logic[14:0] row;
 logic[24:0] idx;
 integer writes=0,reads=0,delay=0,age=0;
 bit drive,configured;
 assign dq=drive?q:32'bz;
 always @(negedge clk) if(!rst_n) begin configured<=0; age<=0; drive<=0; reads<=0; writes<=0; delay<=0; end else begin
  drive<=0;
  if(configured) age<=age+1;
  if(age>380) $fatal(1,"refresh timeout");
  if(writes>0) begin
   ram[idx]<=dq; idx<=idx+1; writes<=writes-1;
  end
  if(delay>0) delay<=delay-1;
  else if(reads>0) begin
   drive<=1; q<=ram[idx] ^ ((fault && idx==25'h18007ff)?32'd1:32'd0);
   idx<=idx+1; reads<=reads-1;
  end
  if((reads>0 || writes>0) && cmd!=7) $fatal(1,"burst interrupted");
  case(cmd)
   0: begin if(a!=13'h022 || ba!=0) $fatal; configured<=1; age<=0; end
   1: age<=0;
   3: row<={ba,a};
   4,5: begin
    if(!configured || !a[10] || a[1:0]!=0 || ba!=row[14:13]) $fatal;
    if(cmd==4) begin
     ram[{row,a[9:0]}]<=dq; idx<={row,a[9:0]}+1; writes<=3;
    end else begin idx<={row,a[9:0]}; reads<=4; delay<=1; end
   end
   default: ;
  endcase
 end
endmodule
