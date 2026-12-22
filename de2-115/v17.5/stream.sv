// 131072 1 KiB slots. Producer publishes only after the final acknowledged write.
// Consumer retires a slot only when its result has a reserved output register.
module stream(input wire clk,rst_n,input wire[7:0] rx,input wire rv,output wire accept,
 output wire[7:0] tx,output wire tv,input wire tr,
 output wire[12:0] a,inout wire[31:0] dq,output wire[2:0] cmd,output wire[1:0] ba,
 output wire run,idle,completed,start,ready,done,output wire [3:0] digit,
 output wire [16:0] first,input wire fetch,launch,spill,trap,input wire [16:0] slot);
 logic [31:0] received,retired,ticks,busy_ticks;
 logic [16:0] target;
 // The testbench seeds both counters equally to cross bank and rollover boundaries.
`ifdef VERILATOR
 logic [31:0] seed_ticket;
 initial if (!$value$plusargs("base=%h",seed_ticket)) seed_ticket=0;
`else
 wire [31:0] seed_ticket=0;
`endif
 logic [9:0] wp,rp;
 logic [31:0] word_in;
 logic [127:0] burst;
 logic [511:0] result;
 logic [6:0] left;
 logic fetching,loaded,busy,complete,pending;
 logic [31:0] duration;
 wire ack;
 wire [319:0] scores;

 wire [127:0] rd;
 wire [31:0] depth=received-retired;
 assign first=retired[16:0];
 assign run=depth!=0 && !trap;
 assign idle=loaded && ready && target==retired[16:0];
 assign completed=complete && !tv;
 assign start=launch;
 enum logic[1:0] {FREE,WRITE,READ,UNPACK} state;
 assign accept=depth<32'd131072 && !pending;
 assign tx=result[7:0];
 assign tv=left!=0;
 wire [24:0] address={state==WRITE ? received[16:0] : target,state==WRITE ? wp[9:2] : rp[9:2]};
 dram memory(clk,rst_n,state==WRITE || state==READ,state==WRITE,address,word_in,ack,rd,a,dq,cmd,ba);
 wire [7:0] unused_debug; wire [3:0] unused_marks;
 core cnn(clk,rst_n,target[0],retired[0],state==UNPACK,rp,burst[7:0],
          launch,ready,done,digit,scores,11'd0,unused_debug,unused_marks);
 always_ff @(posedge clk or negedge rst_n)
 if(!rst_n) begin
  target<=0; state<=FREE; received<=seed_ticket; retired<=seed_ticket; wp<=0; rp<=0; pending<=0;
  fetching<=0; loaded<=0; busy<=0; complete<=0; left<=0;
  ticks<=0; busy_ticks<=0; duration<=0;
 end else begin
  ticks<=ticks+1'b1;
  if(rv && accept) begin
   word_in<={rx,word_in[31:8]};
   if(wp[1:0]==3) pending<=1; else wp<=wp+1'b1;
  end
  // Pin the read slot until the final beat, even if retirement overlaps.
  if(!fetching && !loaded) begin
   if(fetch) begin target<=slot; fetching<=1; end
   else if(busy && depth>=2) begin target<=retired[16:0]+17'd1; fetching<=1; end
  end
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
