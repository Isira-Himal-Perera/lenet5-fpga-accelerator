`timescale 1ns/1ps
module tb_board;
    bit clk=0, key=0, rx=1;
    wire tx;
    always #10 clk=!clk;
    wire [6:0] hex0;
    wire [6:0] h4,h5,h6,h7;
    wire [27:0] display_count={h7,h6,h5,h4};
    board dut(clk,key,rx,tx,hex0,h4,h5,h6,h7);
    localparam BIT_NS=8680;
    logic [7:0] image[0:1023], maps[0:1575], packet[0:46];
    logic [31:0] expected[0:9];
    task automatic send_byte(input logic [7:0] b);
        rx=0; #(BIT_NS);
        for(int k=0;k<8;k++) begin rx=b[k]; #(BIT_NS); end
        rx=1; #(BIT_NS);
    endtask
    task automatic receive_byte(output logic [7:0] b);
        @(negedge tx);
        #(BIT_NS+BIT_NS/2);
        for(int k=0;k<8;k++) begin b[k]=tx; #(BIT_NS); end
        if(!tx) $fatal(1,"Invalid stop bit");
    endtask
    initial begin
        logic [7:0] data;
        logic [31:0] score;
        $readmemh("../sw/export/input_img_0.hex",image);
        $readmemh("vectors/maps0.hex",maps);
        $readmemh("vectors/scores0.hex",expected);
        repeat(5) @(negedge clk);
        if(hex0!==7'h3f) $fatal(1,"Missing reset dash");
        key=1;
        repeat(5) @(negedge clk);
        send_byte("I"); send_byte("M");
        for(int i=0;i<1024;i++) send_byte(image[i]);
        for(int i=0;i<47;i++) receive_byte(packet[i]);
        if(hex0!==7'h78) $fatal(1,"Expected HEX0 digit 7");
        if({packet[6],packet[5],packet[4],packet[3]}!==32'd3966) $fatal(1,"UART count");
        if(display_count!=={7'h30,7'h10,7'h02,7'h12}) $fatal(1,"Expected 3965 got %h", display_count);
        if(packet[0]!="L" || packet[1]!="N" || packet[2]!=7) $fatal(1,"Bad header/digit");
        for(int i=0;i<10;i++) begin
            for(int j=0;j<4;j++) score[j*8+:8]=packet[7+4*i+j];
            if(score!==expected[i]) $fatal(1,"UART score %0d",i);
        end
        $display("UART core cycles %0d",{packet[6],packet[5],packet[4],packet[3]});
        fork
        send_byte("F");
        begin
        for(int i=0;i<1576;i++) begin
            receive_byte(data);
            if(data!==maps[i]) $fatal(1,"UART map offset %0d",i);
        end
        end
        join
        if(hex0!==7'h78) $fatal(1,"Lost digit during map read");
        if(display_count!=={7'h30,7'h10,7'h02,7'h12}) $fatal(1,"Lost count");
        key=0; repeat(3) @(negedge clk);
        if(hex0!==7'h3f) $fatal(1,"KEY0 failed");
        if(display_count!=={4{7'h3f}}) $fatal(1,"Timer reset");
        $display("PASS HEX7..4 display 3965, hold and reset");
        $display("PASS HEX0 digit 7, map hold and KEY0 reset");
        $display("PASS UART image, header, digit, ten logits and 1576 map bytes");
        $finish;
    end
    initial begin
        repeat(15000000) @(posedge clk);
        $fatal(1,"Serial transaction timed out");
    end
endmodule
