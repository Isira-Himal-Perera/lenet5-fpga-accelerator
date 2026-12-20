// Byte-stream bridge. Connect to UART RX/TX or other byte transport.
// RX: 49 4d + 1024 unsigned pixels. TX: 4c 4e + digit + cycles LE + 10 signed logits LE.
// IZ: nonzero literals, 00 followed by zero run length minus one.
module lenet_io_bridge (
 input logic clk, rst_n,
 input logic [7:0] rx_data, input logic rx_valid,
 output logic [7:0] tx_data, output logic tx_valid, input logic tx_ready,
 output logic image_we, output logic [9:0] image_addr, output logic [7:0] image_data,
 output logic core_start, input logic core_ready, core_done,
 input logic [3:0] core_digit, input logic [319:0] core_logits,
 output wire [10:0] debug_addr, input logic [7:0] debug_data, output wire request, input wire grant, output wire completed
);
 typedef enum logic [3:0] {SYNC_I,SYNC_M,LOAD,LAUNCH,RUN,REPLY,MAPS,MAP_WAIT,MAP_CAPTURE,LITERAL,RUN_LENGTH,ZEROS} state_t;
 state_t state;
 logic [7:0] remaining;
 logic [9:0] count;
 logic [31:0] cycles;
 logic [375:0] packet; // 47 bytes
 logic [10:0] tx_index;
 // After each accepted byte, two wait states let the
 // output register capture its byte before tx_valid is asserted.
 assign debug_addr=(state==SYNC_I) ? 11'd0 : tx_index;
 assign image_we = (state==LOAD && rx_valid) ||
                   (state==LITERAL && rx_valid && rx_data!=0) || state==ZEROS;
 assign image_addr=count;
 assign image_data=state==ZEROS ? 8'd0 : rx_data;
 assign request=state==LAUNCH && core_ready;
 assign completed=core_done;
 assign core_start=request && grant;
 assign tx_valid=state==REPLY || state==MAPS;
 assign tx_data=state==MAPS ? debug_data : packet[tx_index*8 +: 8];
 always_ff @(posedge clk or negedge rst_n) begin
  if (!rst_n) begin remaining<=0; state<=SYNC_I; count<=0; cycles<=0; packet<=0; tx_index<=0; end
  else case(state)
   SYNC_I: if(rx_valid && rx_data==8'h49) state<=SYNC_M; else if(rx_valid && rx_data==8'h46) begin tx_index<=0; state<=MAP_WAIT; end
   SYNC_M: if(rx_valid) begin if(rx_data==8'h4d) begin state<=LOAD; count<=0; end else if(rx_data==8'h5a) begin state<=LITERAL; count<=0; end else if(rx_data!=8'h49) state<=SYNC_I; end
   LOAD: if(rx_valid) begin if(count==1023) state<=LAUNCH; else count<=count+1'b1; end
   LITERAL: if(rx_valid) begin
       if(rx_data==0) state<=RUN_LENGTH;
       else if(count==1023) state<=LAUNCH;
       else count<=count+1'b1;
   end
   RUN_LENGTH: if(rx_valid) begin
       if({2'b0,rx_data} > 10'd1023-count) state<=SYNC_I;
       else begin remaining<=rx_data; state<=ZEROS; end
   end
   // <=256 expansion clocks, shorter than one UART byte at either build rate.
   ZEROS: begin
       if(count==1023) state<=LAUNCH;
       else begin
           count<=count+1'b1;
           if(remaining==0) state<=LITERAL;
           else remaining<=remaining-1'b1;
       end
   end
   LAUNCH: if(core_start) begin cycles<=0; state<=RUN; end
   RUN: begin cycles<=cycles+1'b1; if(core_done) begin packet<={core_logits, (cycles+32'd1), 4'b0,core_digit,8'h4e,8'h4c}; tx_index<=0; state<=REPLY; end end
   REPLY: if(tx_ready) begin if(tx_index==46) begin state<=SYNC_I; tx_index<=0; end else tx_index<=tx_index+1'b1; end
   MAP_WAIT: state<=MAP_CAPTURE;
   MAP_CAPTURE: state<=MAPS;
   MAPS: if(tx_ready) begin
       if(tx_index==1575) state<=SYNC_I;
       else begin tx_index<=tx_index+1'b1; state<=MAP_WAIT; end
   end
   default: state<=SYNC_I;
  endcase
 end
endmodule
