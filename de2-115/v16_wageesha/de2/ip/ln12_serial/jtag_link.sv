// One outstanding request. MSB sequence, control, then up to 30 bytes MSB first.
// Host holds source until matching acknowledgement and reads the stable reply twice.
module jtag_link(input wire clk,rst_n,accept,output wire [7:0] rx,output wire rv,
                 input wire [7:0] tx,input wire tv,output wire tr);
    wire [255:0] source_word;
    logic [7:0] ack,seq;
    logic [239:0] reply,buffer_in;
    wire [255:0] probe_word={8'hA5,ack,reply};
`ifdef VERILATOR
    logic [255:0] stimulus;
    assign source_word=stimulus;
`else
    altsource_probe #(.sld_auto_instance_index("YES"),.sld_instance_index(0),
      .instance_id("LN16"),.probe_width(256),.source_width(256),
      .source_initial_value("0"),.enable_metastability("YES")) isp
      (.probe(probe_word),.source(source_word),.source_clk(clk),.source_ena(1'b1));
`endif
    logic [255:0] prev,s;
    logic [4:0] left;
    logic reading,armed;
    wire [7:0] tag_in=s[255:248];
    assign rx=buffer_in[239:232];
    assign rv=left!=0 && !reading;
    assign tr=left!=0 && reading;
    always_ff @(posedge clk or negedge rst_n)
      if(!rst_n) begin
        ack<=0; seq<=0; prev<='1; s<='1; left<=0; reading<=0;
        armed<=0; reply<=0; buffer_in<=0;
      end else begin
        prev<=source_word; s<=prev;
        if(left!=0) begin
          if(reading ? tv : accept) begin
            if(reading) reply<={reply[231:0],tx};
            else buffer_in<={buffer_in[231:0],8'd0};
            left<=left-1'b1;
            if(left==1) ack<=seq;
          end
        end else if(s==prev && prev==source_word) begin
          if(s==0) begin armed<=1; ack<=0; end
          else if(armed && tag_in!=ack && tag_in!=0 && s[246:240]>=1 && s[246:240]<=30) begin
            seq<=tag_in; reading<=s[247]; left<=s[244:240]; buffer_in<=s[239:0]; reply<=0;
          end
        end
      end
endmodule
