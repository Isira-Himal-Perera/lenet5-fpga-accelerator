#!/usr/bin/env bash
# Direct V17.5 timing from acknowledged upload to launch and done.
set -euo pipefail
cd "$(dirname "$0")"
python3 prepare.py
cd project
cp ../../v16/de2/ip/ln12_cnn/core.sv legacy.sv
sed '64,$d' ../../v17.5/tb.sv >old_tb.sv
cat >>old_tb.sv <<'SV'
integer t=0,t0,tl;
always @(posedge clk) begin
 t<=t+1;
 if(b.pending && b.ack && &b.wp) t0<=t;
 if(launch) tl<=t;
 if(done) begin
  $display("V17.5 load to launch=%0d, inference=%0d, total=%0d, digit=%0d",tl-t0,t-tl,t-t0,digit);
  if(digit!=7) $fatal;
  $finish;
 end
end
initial begin
 repeat(4) @(negedge clk); rst_n=1;
 $readmemh("../../v16/sw/export/input_img_0.hex",pix);
 for(integer i=0;i<1024;i++) send(pix[i]);
 repeat(20000) @(negedge clk); $fatal;
end
endmodule
SV
V=(python3 -m verilator)
if ! python3 -m verilator --version >/dev/null 2>&1; then V=(verilator); fi
"${V[@]}" --binary --timing -j 4 -Wno-fatal --top-module tb --Mdir old_obj old_tb.sv ../../v17.5/stream.sv ../../v16/de2/dram.sv legacy.sv ip/ln12_cnn/{conv*,dense,line*,pool*}.sv ip/scheduler/*.*v >old.log 2>&1 || { tail -20 old.log; exit 1; }
old_obj/Vtb
