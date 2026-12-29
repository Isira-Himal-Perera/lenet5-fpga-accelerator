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
bit fault;
memory_model dram_sim(CLOCK_50,KEY0,DRAM_ADDR,DRAM_BA,{DRAM_RAS_N,DRAM_CAS_N,DRAM_WE_N},DRAM_DQ,fault);
initial begin
 #100; KEY0=1;
 wait(dut.passed||dut.failed); if(!dut.passed) $fatal;
 #100; KEY0=0; fault=1; #100; KEY0=1;
 wait(dut.passed||dut.failed); if(!dut.failed || dut.addr!=25'h18007fc) $fatal;
 $display("PASS clean sweep and injected error in bank 3"); $finish;
end
initial begin repeat(1000000) @(posedge CLOCK_50); $fatal; end
endmodule
