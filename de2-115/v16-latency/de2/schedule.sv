// Exhaustive firmware scheduling test with instantaneous peripheral responses.
module schedule;
 bit clk,rst_n,run,completed;
 wire idle=1;
 wire[16:0] first=0,limit=100000; wire [16:0] slot;
 wire fetch,launch,spill,finish_batch;
 integer reads=0,starts=0,writes=0;
 rv_control supervisor(.*);
 always #1 clk=~clk;
 initial begin #10; rst_n=1; run=1; #100000000; $fatal; end
 always @(posedge clk) if(run) begin
  if(supervisor.trap) $fatal;
  if(fetch) begin
   if(slot!=reads || reads!=starts) $fatal;
   reads<=reads+1;
  end
  if(launch) begin
   if(slot!=starts || reads!=starts+1 || starts!=writes) $fatal;
   starts<=starts+1; completed<=1;
  end
  if(spill) begin
   if(slot!=writes || starts!=writes+1 || !completed) $fatal;
   writes<=writes+1; completed<=0;
  end
  if(finish_batch) begin
   if(writes!=100000 || reads!=100000 || starts!=100000) $fatal;
   $display("PASS firmware schedule for 100000 slots (mock peripherals)");
   $finish;
  end
 end
endmodule
