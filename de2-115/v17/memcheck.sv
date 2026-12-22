module memcheck #(parameter integer WIDTH=23)(input wire CLOCK_50,KEY0,output wire[6:0] HEX0,HEX4,HEX5,HEX6,HEX7,
output wire[12:0] DRAM_ADDR,inout wire[31:0] DRAM_DQ,output wire[1:0] DRAM_BA,
output wire[3:0] DRAM_DQM,output wire DRAM_CLK,DRAM_CKE,DRAM_CS_N,DRAM_RAS_N,DRAM_CAS_N,DRAM_WE_N);
// Separate destructive diagnostic. Two complete write/read passes.
wire clk,rst_n,ack;
ln12_clock timing(clk,rst_n,CLOCK_50,KEY0);
assign DRAM_CLK=~clk;
assign DRAM_CKE=1;
assign DRAM_CS_N=0;
assign DRAM_DQM=0;
logic [WIDTH+1:0] count;
logic reading,invert,passed,failed;
wire[24:0] addr={count[WIDTH+1:WIDTH],{(23-WIDTH){1'b0}},count[WIDTH-1:0]};
function automatic logic [31:0] pattern(input logic [24:0] a);
 pattern={a[6:0],a} ^ (invert?32'h55555555:32'haaaaaaaa);
endfunction
wire[31:0] expected=pattern(addr);
wire[127:0] burst={pattern(addr+25'd3),pattern(addr+25'd2),pattern(addr+25'd1),expected};
wire[127:0] rd;
dram memory(clk,rst_n,!passed&&!failed,!reading,addr,expected,ack,rd,
 DRAM_ADDR,DRAM_DQ,{DRAM_RAS_N,DRAM_CAS_N,DRAM_WE_N},DRAM_BA);
always_ff @(posedge clk or negedge rst_n)
 if(!rst_n) begin count<=0; reading<=0; invert<=0; passed<=0; failed<=0; end
 else if(ack) begin
  if(reading && rd!==burst) failed<=1;
  else begin
   count<=count+{{(WIDTH-1){1'b0}}, (reading ? 3'd4 : 3'd1)};
   if((&count[WIDTH+1:2]) && (reading || (&count[1:0]))) begin
    reading<=!reading;
    if(reading) begin
     if(invert) passed<=1;
     else invert<=1;
    end
   end
  end
 end
assign HEX0=failed?7'b0001110:passed?7'b0001100:7'b0111111;
assign {HEX4,HEX5,HEX6,HEX7}=28'hfffffff;
endmodule
