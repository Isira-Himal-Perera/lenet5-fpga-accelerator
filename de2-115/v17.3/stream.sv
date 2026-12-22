// Four 1 KiB slots. Producer publishes only after the final acknowledged write.
// Consumer retires a slot only when its result has a reserved output register.
module stream(input wire clk,rst_n,input wire[7:0] rx,input wire rv,output wire accept,
 output wire[7:0] tx,output wire tv,input wire tr,
 output wire[12:0] a,inout wire[31:0] dq,output wire[2:0] cmd,output wire[1:0] ba,
 output logic[31:0] received,retired,ticks,busy_ticks,output wire trap);
 logic [9:0] wp,rp;
 logic [31:0] word_in;
 logic [127:0] burst;
 logic [511:0] result;
 logic [6:0] left;
 logic fetching,loaded,busy,complete,pending;
 logic [31:0] duration;
 wire fetch,launch,spill,ready,done,ack;
 wire [319:0] scores;
 wire [3:0] digit;
 wire [127:0] rd;
 wire [31:0] depth=received-retired;
 wire [16:0] slot;
 scheduler supervisor(.clk,.rst_n,.run(depth!=0),.first(retired[16:0]),
  .idle(loaded && ready),.completed(complete && !tv),.fetch,.launch,.spill,.slot,.trap);
 enum logic[1:0] {FREE,WRITE,READ,UNPACK} state;
 assign accept=depth<4 && !pending;
 assign tx=result[7:0];
 assign tv=left!=0;
 wire [24:0] address={15'd0,state==WRITE ? {received[1:0],wp[9:2]} : {retired[1:0],rp[9:2]}};
 dram memory(clk,rst_n,state==WRITE || state==READ,state==WRITE,address,word_in,ack,rd,a,dq,cmd,ba);
 core cnn(clk,rst_n,retired[0],retired[0],state==UNPACK,rp,burst[7:0],
          launch,ready,done,digit,scores,11'd0,,);
 always_ff @(posedge clk or negedge rst_n)
 if(!rst_n) begin
  state<=FREE; received<=0; retired<=0; wp<=0; rp<=0; pending<=0;
  fetching<=0; loaded<=0; busy<=0; complete<=0; left<=0;
  ticks<=0; busy_ticks<=0; duration<=0;
 end else begin
  ticks<=ticks+1'b1;
  if(rv && accept) begin
   word_in<={rx,word_in[31:8]};
   if(wp[1:0]==3) pending<=1; else wp<=wp+1'b1;
  end
  if(fetch) fetching<=1;
  case(state)
   FREE: if(fetching) state<=READ; else if(pending) state<=WRITE;
   WRITE: if(ack) begin
    pending<=0; wp<=wp+1'b1; state<=FREE;
    if(&wp) received<=received+1'b1;
   end
   READ: if(ack) begin burst<=rd; state<=UNPACK; end
   UNPACK: begin
    rp<=rp+1'b1; burst<=burst>>8;
    if(&rp) begin loaded<=1; fetching<=0; state<=FREE; end
    else if(&rp[3:0]) state<=READ;
   end
  endcase
  if(launch) begin busy<=1; loaded<=0; duration<=0; end
  if(busy) begin duration<=duration+1'b1; busy_ticks<=busy_ticks+1'b1; end
  if(done) begin busy<=0; complete<=1; end
  if(tv && tr) begin left<=left-1'b1; result<=result>>8; end
  if(spill) begin
   result<={busy_ticks,received,retired,ticks,duration,scores,28'd0,digit};
   left<=64; retired<=retired+1'b1; complete<=0;
  end
 end
endmodule
