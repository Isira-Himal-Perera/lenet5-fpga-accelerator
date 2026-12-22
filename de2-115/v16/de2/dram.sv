// 32M words, 4 banks, 8192 rows, 1024 columns. Hold request through ack.
module dram(input wire clk,rst_n,req,wr,input wire[24:0] addr,input wire[31:0] wd,
 output logic ack,output logic[127:0] rd,output logic[12:0] a,inout wire[31:0] dq,
 output logic[2:0] cmd,output logic[1:0] ba);
 localparam logic [2:0] NOP=7,PRE=2,REF=1,MODE=0,ACT=3,READ=5,WRITE=4;
 enum logic[3:0] {POWER,INIT1,INIT2,SETMODE,IDLE,COLUMN,RETURN_DATA,BEAT1,BEAT2,BEAT3,RELEASE_BUS} state;
 logic[13:0] delay_count;
 logic[9:0] age;
 logic drive;
 logic[31:0] data;
 assign dq=drive?data:32'bz;
 always_ff @(posedge clk or negedge rst_n)
 if(!rst_n) begin
  state<=POWER; delay_count<=11000; cmd<=NOP; drive<=0; ack<=0; age<=0; a<=0; ba<=0;
 end else begin
  cmd<=NOP; drive<=0; ack<=0;
  if(age<500) age<=age+1'b1;
  if(delay_count!=0) delay_count<=delay_count-1'b1;
  else case(state)
   POWER: begin cmd<=PRE; a<=13'h400; delay_count<=2; state<=INIT1; end
   INIT1,INIT2: begin cmd<=REF; age<=0; delay_count<=5; state<=state==INIT1?INIT2:SETMODE; end
   SETMODE: begin cmd<=MODE; a<=13'h222; delay_count<=2; state<=IDLE; end
   IDLE: if(age>=330) begin cmd<=REF; age<=0; delay_count<=5; end
         else if(req) begin cmd<=ACT; a<=addr[22:10]; ba<=addr[24:23]; delay_count<=1; state<=COLUMN; end
   COLUMN: begin
    cmd<=wr?WRITE:READ; a<={3'b001,addr[9:0]}; drive<=wr; data<=wd;
    delay_count<=2; state<=RETURN_DATA;
   end
   RETURN_DATA: if(wr) begin ack<=1; state<=RELEASE_BUS; end
                else begin rd[31:0]<=dq; state<=BEAT1; end
   BEAT1: begin rd[63:32]<=dq; state<=BEAT2; end
   BEAT2: begin rd[95:64]<=dq; state<=BEAT3; end
   BEAT3: begin rd[127:96]<=dq; ack<=1; state<=RELEASE_BUS; end
   RELEASE_BUS: state<=IDLE;
   default: state<=POWER;
  endcase
 end
endmodule
