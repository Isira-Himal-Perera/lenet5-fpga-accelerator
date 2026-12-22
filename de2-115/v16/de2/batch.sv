module batch(input wire clk,rst_n,input wire[7:0] rx,input wire rv,output wire accept,
 output wire[7:0] tx,output wire tv,input wire tr,
 output wire[12:0] a,inout wire[31:0] dq,output wire[2:0] cmd,output wire[1:0] ba,
 output wire start,ready,done,output wire[3:0] digit,
 output wire run,idle,output logic completed,output logic[16:0] first,limit,
 input wire fetch,launch,spill,finish_batch,input wire[16:0] slot);
 enum logic[3:0] {HEADER,PARSE,UPLOAD,WRITE_IN,FREE,FILL,UNPACK,SAVE,READ_OUT,SEND,DEBUG_WAIT,DEBUG_SEND} state;
 logic[47:0] header;
 logic[2:0] h;
 logic[16:0] frame;
 logic[9:0] pos;
 logic[127:0] data; logic[31:0] cycles,elapsed;
 wire[3:0] milestones; logic[63:0] profile;
 logic[511:0] record;
 logic[16:0] launched_slot; logic busy,active,inspect;
 logic[10:0] debug_addr;
 wire[7:0] debug_data;
 wire[319:0] scores;
 wire ack;
 wire[127:0] rd;
 assign idle=state==FREE;
 assign run=idle || state==FILL || state==UNPACK || state==SAVE;
 assign start=launch && idle && ready && !busy;
 wire results=state==SAVE || state==READ_OUT;
 wire[24:0] address=results?{4'hf,frame,pos[5:2]}:{frame,pos[9:2]};
 dram memory(clk,rst_n,results || state==FILL || state==WRITE_IN,state==WRITE_IN || state==SAVE,
 address,state==SAVE?record[31:0]:data[31:0],ack,rd,a,dq,cmd,ba);
 core cnn(clk,rst_n,frame[0],active,state==UNPACK,pos,data[7:0],start,ready,done,digit,scores,debug_addr,debug_data,milestones);
 assign accept=state==HEADER || state==UPLOAD;
 assign tv=state==SEND || state==DEBUG_SEND;
 assign tx=state==DEBUG_SEND?debug_data:data[7:0];
 always_ff @(posedge clk or negedge rst_n)
 if(!rst_n) begin
  state<=HEADER; h<=0; busy<=0; active<=0; completed<=0; elapsed<=0; debug_addr<=0;
 end else begin
  if(run) elapsed<=elapsed+1'b1;
  if(start) begin launched_slot<=slot; busy<=1; active<=slot[0]; cycles<=1; completed<=0; end
  else if(busy) cycles<=cycles+1'b1;
  if(start) profile<=0;
  else for(integer k=0;k<4;k=k+1) if(milestones[k]) profile[k*16+:16]<=cycles[15:0];
  if(done) begin
   completed<=1; busy<=0;
   record<={profile,15'd0,launched_slot,elapsed+32'd1,cycles,scores,28'd0,digit};
  end
  case(state)
   HEADER: if(rv) begin
    header<={rx,header[47:8]};
    if(h==5) begin h<=0; state<=PARSE; end else h<=h+1'b1;
   end
   PARSE: begin
    first<=header[40:24]; frame<=header[40:24]; limit<=header[40:24]+header[16:0];
    pos<=0; elapsed<=0; completed<=0; inspect<=header[22];
    if(header[21:0]==0 || {1'b0,header[21:0]}+{1'b0,header[45:24]}>100000 || header[47:46]!=0) state<=HEADER;
    else state<=header[23]?FREE:UPLOAD;
   end
   UPLOAD: if(rv) begin
    data<={rx,data[31:8]};
    if(pos[1:0]==3) state<=WRITE_IN; else pos<=pos+1'b1;
   end
   WRITE_IN: if(ack) begin
    pos<=pos+1'b1; state<=UPLOAD;
    if(pos==1023) begin frame<=frame+1'b1; if(frame+1==limit) state<=FREE; end
   end
   FREE: begin
    pos<=0;
    if(fetch) begin frame<=slot; state<=FILL; end
    if(spill) begin frame<=slot; state<=SAVE; end
    if(finish_batch) begin frame<=first; state<=READ_OUT; end
   end
   FILL: if(ack) begin data<=rd; state<=UNPACK; end
   UNPACK: begin
    pos<=pos+1'b1; data<=data>>8;
    if(pos==1023) state<=FREE; else if(pos[3:0]==15) state<=FILL;
   end
   SAVE: if(ack) begin
    record<=record>>32; pos<=pos+10'd4;
    if(pos==60) state<=FREE;
   end
   READ_OUT: if(ack) begin data<=rd; state<=SEND; end
   SEND: if(tr) begin
    pos<=pos+1'b1; data<=data>>8;
    if(pos[3:0]==15) state<=READ_OUT;
    if(pos==63) begin
     pos<=0; frame<=frame+1'b1;
     if(frame+1==limit) begin state<=inspect?DEBUG_WAIT:HEADER; debug_addr<=0; h<=0; end
    end
   end
   DEBUG_WAIT: if(h==3) begin h<=0; state<=DEBUG_SEND; end else h<=h+1'b1;
   DEBUG_SEND: if(tr) begin debug_addr<=debug_addr+1'b1; state<=debug_addr==1575?HEADER:DEBUG_WAIT; end
   default: state<=HEADER;
  endcase
 end
endmodule
