// 131072 1 KiB slots. Producer publishes only after the final acknowledged write.
// Consumer retires a slot only when its result has a reserved output register.
module stream(input wire clk,rst_n,input wire[7:0] rx,input wire rv,output wire accept,
 output wire[7:0] tx,output wire tv,input wire tr,
 output wire[12:0] a,inout wire[31:0] dq,output wire[2:0] cmd,output wire[1:0] ba,
 output wire run,idle,completed,start,ready,done,output wire [3:0] digit,
 output wire [16:0] first,input wire fetch,launch,spill,trap,input wire [16:0] slot,
 output wire [19:0] SRAM_ADDR,inout wire [15:0] SRAM_DQ,
 output wire SRAM_CE_N,SRAM_OE_N,SRAM_WE_N,SRAM_LB_N,SRAM_UB_N);
 logic [31:0] received,retired,ticks,busy_ticks;
 logic [16:0] target;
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
 enum logic[3:0] {HEADER,PARSE,UPLOAD,EXEC,LIVE,WAIT_WRITE,DRAIN,REJECT,PROBE_LOAD,PROBE_WAIT,PROBE_SEND,BYPASS} phase;
 logic saving;
 logic bypass,settled;
 logic [9:0] index_px;
 wire probing=phase==PROBE_SEND;
 assign first=retired[16:0];
 assign run=(phase==EXEC || phase==LIVE) && depth!=0 && !trap;
 assign idle=ready && (phase==LIVE ? depth!=0 : loaded && target==retired[16:0]);
 assign completed=complete && left==0 && !saving;
 assign start=launch;
 enum logic[1:0] {FREE,WRITE,READ,UNPACK} state;

 // Three-byte little endian command: count, full records, live stream, replay.

 logic [23:0] header;
 logic [1:0] h;
 logic [17:0] saved_count,count;
 logic wide;
 wire [17:0] requested=header[17:0];
 logic [19:0] ptr;
 logic [5:0] words_left;
 logic [2:0] delay_sr;
 logic [17:0] remaining;
 logic [15:0] readword;
 logic [1:0] bytes_left;
 wire [7:0] unused_debug; wire [3:0] unused_marks;
 wire reading=phase==DRAIN && bytes_left==0;
 assign SRAM_ADDR=ptr;
 assign SRAM_DQ=saving ? result[15:0] : 16'bz;
 assign SRAM_LB_N=0;
 assign SRAM_UB_N=0;
 assign SRAM_CE_N=!(saving || reading);
 assign SRAM_OE_N=!reading;
 // Registered strobe avoids combinational counter glitches.
 logic write_n;
 assign SRAM_WE_N=write_n;
 assign accept=phase==HEADER || ((phase==UPLOAD || phase==LIVE || phase==PROBE_LOAD) && received<{14'd0,count} && !pending && (phase!=LIVE || depth<2));
 assign tx=probing ? unused_debug : phase==DRAIN ? readword[7:0] : result[7:0];
 assign tv=probing ? settled : phase==DRAIN ? bytes_left!=0 : left!=0;
 wire [24:0] address={state==WRITE ? received[16:0] : target,state==WRITE ? wp[9:2] : rp[9:2]};
 dram memory(clk,rst_n,state==WRITE || state==READ,state==WRITE,address,word_in,ack,rd,a,dq,cmd,ba);

 // Duplicate accepted bytes to the inactive image buffer and SDRAM.
 logic [119:0] pack_bytes;
 wire direct=phase==LIVE || phase==PROBE_LOAD;
 wire row_valid=direct && rv && accept && (&wp[3:0]);
 always_ff @(posedge clk) if(direct && rv && accept)
   pack_bytes<={rx,pack_bytes[119:8]};
 core cnn(clk,rst_n,direct?received[0]:target[0],retired[0],
          row_valid || state==UNPACK,direct?wp:rp,direct?{rx,pack_bytes}:burst,
          launch,ready,done,digit,scores,{probing,index_px},unused_debug,unused_marks);
 always_ff @(posedge clk or negedge rst_n)
 if(!rst_n) begin
  phase<=HEADER; bypass<=0; settled<=0; index_px<=0; h<=0; saved_count<=0; saving<=0; write_n<=1;
  bytes_left<=0; ptr<=0; delay_sr<=0; count<=0; wide<=0;
  target<=0; state<=FREE; received<=0; retired<=0; wp<=0; rp<=0; pending<=0;
  fetching<=0; loaded<=0; busy<=0; complete<=0; left<=0;
  ticks<=0; busy_ticks<=0; duration<=0;
 end else begin
  ticks<=ticks+1'b1;
  if(rv && accept && phase!=HEADER) begin
   word_in<={rx,word_in[31:8]};
   if(wp[1:0]==3) pending<=1; else wp<=wp+1'b1;
  end
  // Pin the read slot until the final beat, even if retirement overlaps.
  if(!direct && !fetching && !loaded) begin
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
    rp<=rp+10'd16;
    if(&rp[9:4]) begin loaded<=1; fetching<=0; state<=FREE; end
    else state<=READ;
   end
  endcase
  if(launch) begin busy<=1; loaded<=0; duration<=0; end
  if(busy) begin duration<=duration+1'b1; busy_ticks<=busy_ticks+1'b1; end
  if(done) begin busy<=0; complete<=1; end

  case(phase)
   HEADER: if(rv) begin
    header<={rx,header[23:8]};
    if(h==2) begin h<=0; phase<=PARSE; end else h<=h+1'b1;
   end
   PARSE: begin
    count<=requested; wide<=header[21]; ptr<=0;
    received<=0; retired<=0; ticks<=0; busy_ticks<=0;
    bypass<=header[19]; index_px<=0; settled<=0;
    // Single-frame service commands. Probe the actual image store before launch.
    if(header==24'h040001) begin saved_count<=0; phase<=PROBE_LOAD; end
    else if(header==24'h840001 && saved_count==1) begin
      target<=0; fetching<=1; phase<=PROBE_WAIT;
    end else if(header==24'ha80001 && saved_count==1) begin
      received<=1; phase<=EXEC;
    end else if((header[22] && header[21]) || requested==0 || requested>131072 || header[20:18]!=0 ||
       (header[21] && requested>32768) ||
       (header[23] && (requested!=saved_count || header[22]))) phase<=REJECT;
    else if(header[23]) begin received<={14'd0,requested}; phase<=EXEC; end
    else begin saved_count<=0; phase<=header[22]?LIVE:UPLOAD; end
   end
   PROBE_LOAD: if(received==1) begin saved_count<=1; phase<=PROBE_SEND; end
   PROBE_WAIT: if(loaded) begin loaded<=0; phase<=PROBE_SEND; end
   PROBE_SEND: if(!settled) settled<=1;
               else if(tr) begin
                 settled<=0; index_px<=index_px+1'b1;
                 if(&index_px) phase<=HEADER;
               end
   BYPASS: if(tv && tr) begin
     result<=result>>8; left<=left-1'b1;
     if(left==1) phase<=HEADER;
   end
   UPLOAD: if(received=={14'd0,count}) begin
    saved_count<=count; phase<=EXEC; ticks<=0;
   end
   EXEC: if(spill && retired+1'b1=={14'd0,count}) phase<=bypass ? BYPASS : WAIT_WRITE;
   WAIT_WRITE: if(!saving) begin
    ptr<=0; phase<=DRAIN; remaining<=count; words_left<=wide?32:8;
   end
   LIVE: if(tv && tr) begin
    left<=left-1'b1; result<=result>>8;
    if(left==1 && retired=={14'd0,count}) begin saved_count<=count; phase<=HEADER; end
   end
   DRAIN: if(bytes_left!=0) begin
    if(tr) begin
     readword<=readword>>8; bytes_left<=bytes_left-1'b1;
     if(bytes_left==1) begin
      ptr<=ptr+1'b1; words_left<=words_left-1'b1;
      if(words_left==1) begin
       remaining<=remaining-1'b1; words_left<=wide?32:8;
       if(remaining==1) phase<=HEADER;
      end
     end
    end
   end else if(delay_sr==3) begin
    readword<=SRAM_DQ; bytes_left<=2; delay_sr<=0;
   end else delay_sr<=delay_sr+1'b1;
   default: phase<=REJECT;
  endcase
  if(spill) begin
   retired<=retired+1'b1; complete<=0;
   if(phase==LIVE || bypass) left<=64;
   else begin saving<=1; words_left<=wide?32:8; end
   if(wide || phase==LIVE)
    result<={busy_ticks,received,retired,ticks,duration,scores,28'd0,digit};
   else result<={384'd0,retired,ticks,duration,28'd0,digit};
  end
  if(saving) begin
   delay_sr<=delay_sr+1'b1;
   if(delay_sr==0) write_n<=0;
   if(delay_sr==2) write_n<=1;
   if(delay_sr==4) begin
    delay_sr<=0; ptr<=ptr+1'b1; words_left<=words_left-1'b1;
    result<=result>>16;
    if(words_left==1) saving<=0;
   end
  end
 end
endmodule
