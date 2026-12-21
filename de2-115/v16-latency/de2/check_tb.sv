`timescale 1ns/1ps
module check_tb;
bit CLOCK_50,KEY0;
always #10 CLOCK_50=~CLOCK_50;
wire[6:0] HEX0,HEX4,HEX5,HEX6,HEX7;
wire[12:0] DRAM_ADDR;
wire[31:0] DRAM_DQ;
wire[1:0] DRAM_BA;
wire[3:0] DRAM_DQM;
wire DRAM_CLK,DRAM_CKE,DRAM_CS_N,DRAM_RAS_N,DRAM_CAS_N,DRAM_WE_N;
memcheck #(.WIDTH(11)) dut(.*);
logic[31:0] ram[0:8191],q;
logic[2:0] row;
logic[12:0] idx;
bit r1,r2,drive,fault;
assign #7.5 DRAM_DQ=drive?q:32'bz;
always @(negedge CLOCK_50) begin
 drive<=r2; r2<=r1; r1<=0;
 if(r2) q<=ram[idx] ^ ((fault && idx==8191)?32'd1:32'd0);
 case({DRAM_RAS_N,DRAM_CAS_N,DRAM_WE_N})
 3: row<={DRAM_BA,DRAM_ADDR[0]};
 4: ram[{row,DRAM_ADDR[9:0]}]<=DRAM_DQ;
 5: begin idx<={row,DRAM_ADDR[9:0]};r1<=1;end
 default: ;
 endcase
end
initial begin
 #100; KEY0=1;
 wait(dut.passed||dut.failed); if(!dut.passed) $fatal;
 #100; KEY0=0; fault=1; #100; KEY0=1;
 wait(dut.passed||dut.failed); if(!dut.failed || dut.addr!=25'h18007ff) $fatal;
 $display("PASS clean sweep and injected error in bank 3"); $finish;
end
initial begin repeat(1000000) @(posedge CLOCK_50); $fatal; end
endmodule
