module uart_8n1 #(parameter CLK_HZ=50000000, BAUD=115200)(
 input logic clk,rst_n,rx, output logic tx,
 output logic [7:0] rx_data, output logic rx_valid,
 input logic [7:0] tx_data, input logic tx_valid, output logic tx_ready
);
 localparam DIV=(CLK_HZ+BAUD/2)/BAUD;
 logic r1,r2; logic [1:0] rs; integer rc; logic [2:0] rb; logic [7:0] shift;
 always_ff @(posedge clk or negedge rst_n) begin
 if(!rst_n) begin r1<=1; r2<=1; rs<=0; rc<=0; rb<=0; shift<=0; rx_data<=0; rx_valid<=0; end
 else begin r1<=rx; r2<=r1; rx_valid<=0;
 case(rs)
 0: if(!r2) begin rc<=DIV/2-1; rs<=1; end
 1: if(rc!=0) rc<=rc-1; else if(!r2) begin rc<=DIV-1; rb<=0; rs<=2; end else rs<=0;
 2: if(rc!=0) rc<=rc-1; else begin shift[rb]<=r2; rc<=DIV-1; if(rb==7) rs<=3; else rb<=rb+1'b1; end
 3: if(rc!=0) rc<=rc-1; else begin if(r2) begin rx_data<=shift; rx_valid<=1; end rs<=0; end
 endcase end end
 logic [9:0] frame; logic [3:0] bitno; integer tc; logic busy;
 assign tx_ready=!busy; assign tx=busy?frame[bitno]:1'b1;
 always_ff @(posedge clk or negedge rst_n) begin
 if(!rst_n) begin frame<=10'h3ff; bitno<=0; tc<=0; busy<=0; end
 else if(!busy) begin if(tx_valid) begin frame<={1'b1,tx_data,1'b0}; bitno<=0; tc<=DIV-1; busy<=1; end end
 else if(tc!=0) tc<=tc-1;
 else if(bitno==9) busy<=0;
 else begin bitno<=bitno+1'b1; tc<=DIV-1; end
 end
endmodule
