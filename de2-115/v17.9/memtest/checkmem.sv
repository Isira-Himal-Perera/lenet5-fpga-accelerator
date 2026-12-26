module checkmem #(parameter integer DW=25, SW=20)(input wire CLOCK_50,KEY0,output wire[6:0] HEX0,HEX4,HEX5,HEX6,HEX7,
output wire[12:0] DRAM_ADDR,inout wire[31:0] DRAM_DQ,output wire[1:0] DRAM_BA,
output wire[3:0] DRAM_DQM,output wire DRAM_CLK,DRAM_CKE,DRAM_CS_N,DRAM_RAS_N,DRAM_CAS_N,DRAM_WE_N,output wire [19:0] SRAM_ADDR,inout wire [15:0] SRAM_DQ,output wire SRAM_CE_N,output wire SRAM_OE_N,output wire SRAM_WE_N,output wire SRAM_LB_N,output wire SRAM_UB_N);
 wire clk,rst_n;
 ln12_clock timing(clk,rst_n,CLOCK_50,KEY0);
 assign DRAM_CLK=~clk;
 assign DRAM_CKE=1;
 assign DRAM_CS_N=0;
 assign DRAM_DQM=0;
 wire [2:0] cmd;
 assign {DRAM_RAS_N,DRAM_CAS_N,DRAM_WE_N}=cmd;
 typedef enum logic[3:0] {WRITE_D,READ_D,STEP_D,SET_S,PULSE_S,HOLD_S,READ_S,CHECK_S,FINISH,TIMEOUT} mode_t;
 mode_t state;
 logic [24:0] pos;
 logic inverse,second;
 logic [2:0] wait_s;
 logic [15:0] watchdog;
 logic [15:0] errors;
 logic bad_d,bad_s;
 function automatic [31:0] pattern(input [24:0] index,input inv);
   pattern=32'ha55a_6996 ^ {index[6:0],index} ^ {32{inv}};
 endfunction
 function automatic [15:0] small_pattern(input [24:0] index,input inv);
   small_pattern=inv ? (16'h5aa5 ^ index[19:4]) : (16'ha55a ^ index[15:0]);
 endfunction
 wire ack;
 wire [127:0] rd;
 dram memory(clk,rst_n,state==WRITE_D || state==READ_D,state==WRITE_D,pos,
    pattern(pos,inverse),ack,rd,DRAM_ADDR,DRAM_DQ,cmd,DRAM_BA);
 wire [127:0] expected={pattern(pos+25'd3,inverse),pattern(pos+25'd2,inverse),
                         pattern(pos+25'd1,inverse),pattern(pos,inverse)};
 wire writing=state==SET_S || state==PULSE_S || state==HOLD_S;
 assign SRAM_ADDR=pos[19:0];
 assign SRAM_DQ=writing?small_pattern(pos,inverse):16'bz;
 assign SRAM_LB_N=0;
 assign SRAM_UB_N=0;
 assign SRAM_OE_N=state!=READ_S;
 assign SRAM_CE_N=!writing && state!=READ_S;
 logic we_n;
 assign SRAM_WE_N=we_n;
 wire mismatch_d=state==READ_D && ack && rd!=expected;
 wire mismatch_s=state==READ_S && wait_s==3 && SRAM_DQ!=small_pattern(pos,inverse);
 always_ff @(posedge clk or negedge rst_n)
 if(!rst_n) begin
   pos<=0; state<=WRITE_D; errors<=0; bad_d<=0; bad_s<=0; inverse<=0;
   second<=0; wait_s<=0; we_n<=1; watchdog<=0;
 end else begin
   if(mismatch_d) bad_d<=1;
   if(mismatch_s) bad_s<=1;
   if((mismatch_d || mismatch_s) && !(&errors)) errors<=errors+1'b1;
   if((state==WRITE_D || state==READ_D) && !ack) watchdog<=watchdog+1'b1;
   else watchdog<=0;
   if(&watchdog) state<=TIMEOUT;
   else case(state)
    WRITE_D: if(ack) begin
      if(&pos[DW-1:0]) begin pos<=0; state<=READ_D; end
      else pos<=pos+1'b1;
    end
    READ_D: if(ack) begin
      second<=!second;
      if(&pos[DW-1:2]) begin pos<=0; state<=SET_S; end
      else begin pos<=pos+25'd4; if(second) state<=STEP_D; end
    end
    STEP_D: state<=READ_D;
    SET_S: begin we_n<=0; state<=PULSE_S; end
    PULSE_S: if(wait_s==1) begin we_n<=1; wait_s<=0; state<=HOLD_S; end
             else wait_s<=wait_s+1'b1;
    HOLD_S: if(wait_s==1) begin
      wait_s<=0;
      if(&pos[SW-1:0]) begin pos<=0; state<=CHECK_S; end
      else begin pos<=pos+1'b1; state<=SET_S; end
    end else wait_s<=wait_s+1'b1;
    CHECK_S: state<=READ_S;
    READ_S: if(wait_s==3) begin
      wait_s<=0;
      if(&pos[SW-1:0]) begin
        pos<=0; inverse<=1; state<=inverse?FINISH:WRITE_D;
      end else begin pos<=pos+1'b1; state<=CHECK_S; end
    end else wait_s<=wait_s+1'b1;
    FINISH,TIMEOUT: state<=state;
    default: state<=TIMEOUT;
   endcase
 end
 // Active-low seven segment outputs. Blank, dash, P, F or t.
 assign HEX0=state==TIMEOUT?7'h07:state!=FINISH?7'h3f:errors==0?7'h0c:7'h0e;
 assign HEX4=bad_d?7'h0e:7'h7f;
 assign HEX5=bad_s?7'h0e:7'h7f;
 assign HEX6=inverse?7'h79:7'h40;
 assign HEX7=errors==0?7'h7f:(&errors)?7'h0e:7'h79;
endmodule
