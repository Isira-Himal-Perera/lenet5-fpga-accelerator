// 32M words, 4 banks, 8192 rows, 1024 columns. Hold request through ack.
module dram(input wire clk,rst_n,req,wr,input wire[24:0] addr,input wire[31:0] wd,
 output logic ack,output logic[127:0] rd,output logic[12:0] a,inout wire[31:0] dq,
 output logic[2:0] cmd,output logic[1:0] ba);
 localparam logic [2:0] NOP=7,PRE=2,REF=1,MODE=0,ACT=3,READ=5,WRITE=4;
 enum logic[3:0] {POWER,INIT1,INIT2,SETMODE,IDLE,COLUMN,RETURN_DATA,BEAT1,BEAT2,BEAT3,RELEASE_BUS,SECOND,SECOND1,SECOND2,SECOND3} state;
 logic[13:0] delay_count;
 logic[9:0] age;
 logic drive;
 // Sample one full period after the forwarded rising edge instead of
 // half a period. Transfer to the positive-edge logic half a cycle later.
 (* useioff = 1 *) logic [31:0] dq_sample;
 always_ff @(negedge clk) dq_sample <= dq;
 logic[31:0] data;
 assign dq=drive?data:32'bz;
 always_ff @(posedge clk or negedge rst_n)
 if(!rst_n) begin
  state<=POWER; delay_count<=11000; cmd<=NOP; drive<=0; ack<=0; age<=0; a<=0; ba<=0;
 end else begin
  cmd<=NOP; drive<=0; ack<=0;
  if(age<500) age<=age+1'b1;
  // Always read adjacent aligned bursts in pairs. Activate the other
  // bank during the first read latency, keeping one shared data bus.
  if(state==RETURN_DATA && !wr && delay_count==3) begin
   cmd<=ACT; ba<={addr[3],1'b1}; a<=addr[24:12];
  end
  if(delay_count!=0) delay_count<=delay_count-1'b1;
  else case(state)
   POWER: begin cmd<=PRE; a<=13'h400; delay_count<=2; state<=INIT1; end
   INIT1,INIT2: begin cmd<=REF; age<=0; delay_count<=5; state<=state==INIT1?INIT2:SETMODE; end
   SETMODE: begin cmd<=MODE; a<=13'h222; delay_count<=2; state<=IDLE; end
   IDLE: if(age>=330) begin cmd<=REF; age<=0; delay_count<=5; end
         else if(req) begin cmd<=ACT; a<=addr[24:12]; ba<=addr[3:2]; delay_count<=1; state<=COLUMN; end
   COLUMN: begin
    cmd<=wr?WRITE:READ; a<={3'b001,addr[11:4],addr[1:0]}; drive<=wr; data<=wd;
    delay_count<=wr ? 2 : 3; state<=RETURN_DATA;
   end
   RETURN_DATA: if(wr) begin ack<=1; state<=RELEASE_BUS; end
                else begin rd[31:0]<=dq_sample; state<=BEAT1; end
   // Issue partner READ five clocks after READ, independent of the new input stage.
   BEAT1: begin cmd<=READ; a<={3'b001,addr[11:4],2'b00}; rd[63:32]<=dq_sample; state<=BEAT2; end
   BEAT2: begin rd[95:64]<=dq_sample; state<=BEAT3; end
   BEAT3: begin rd[127:96]<=dq_sample; ack<=1; state<=SECOND; delay_count<=1; end
   SECOND: begin rd[31:0]<=dq_sample; state<=SECOND1; end
   SECOND1: begin rd[63:32]<=dq_sample; state<=SECOND2; end
   SECOND2: begin rd[95:64]<=dq_sample; state<=SECOND3; end
   SECOND3: begin rd[127:96]<=dq_sample; ack<=1; state<=RELEASE_BUS; end
   RELEASE_BUS: state<=IDLE;
   default: state<=POWER;
  endcase
 end
endmodule
