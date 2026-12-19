`timescale 1ns/1ps
module tb_board #(parameter integer BAUD=115200);
    bit clk=0, key=0, rx=1;
    wire tx;
    always #10 clk=!clk;
    wire [6:0] hex0;
    wire [6:0] h4,h5,h6,h7;
    wire [27:0] display_count={h7,h6,h5,h4};
    board dut(clk,key,hex0,h4,h5,h6,h7);
    localparam BIT_NS=(1000000000+BAUD/2)/BAUD;
    logic [7:0] compact[0:1027];
    integer writes=0;
    always @(posedge clk) if(dut.we) begin
        if(dut.addr!==writes[9:0] || dut.pixel!==image[writes]) $fatal(1,"Bad pixel %d",writes);
        writes<=writes+1;
    end
    logic [7:0] image[0:1023], maps[0:1575], packet[0:46];
    logic [31:0] expected[0:9];

    logic [7:0] seq=0;
    logic [239:0] payload;
    task automatic block_cmd(input bit rd,input integer n);
        seq=seq+1;
        dut.serial.stimulus={seq,rd,n[6:0],payload};
        repeat(5) @(negedge clk);
        while(dut.serial.probe_word[247:240]!=seq) @(negedge clk);
        repeat(4) @(negedge clk);
        payload=dut.serial.probe_word[239:0];
    endtask
    initial #2000000 $fatal(1,"timeout");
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

        dut.serial.stimulus=0;
        repeat(10) @(negedge clk);
        for(int i=0;i<1026;i+=30) begin
            payload=0;
            for(int j=0;j<30 && i+j<1026;j++)
                payload[239-j*8-:8]=(i+j==0)?"I":(i+j==1)?"M":image[i+j-2];
            block_cmd(0,i==1020?6:30);
        end
        block_cmd(1,30);
        for(int j=0;j<30;j++) packet[j]=payload[239-j*8-:8];
        block_cmd(1,17);
        for(int j=0;j<17;j++) packet[30+j]=payload[135-j*8-:8];
        if(writes!=1024) $fatal(1,"Pixel count");
        if(hex0!==7'h78) $fatal(1,"Expected HEX0 digit 7");
        if({packet[6],packet[5],packet[4],packet[3]}!==32'd3442) $fatal(1,"Bridge count");
        if(display_count!=={7'h30,7'h19,7'h19,7'h79}) $fatal(1,"Expected 3441 got %h", display_count);
        if(packet[0]!="L" || packet[1]!="N" || packet[2]!=7) $fatal(1,"Bad header/digit");
        for(int i=0;i<10;i++) begin
            for(int j=0;j<4;j++) score[j*8+:8]=packet[7+4*i+j];
            if(score!==expected[i]) $fatal(1,"Bridge score %0d",i);
        end
        $display("Bridge core cycles %0d",{packet[6],packet[5],packet[4],packet[3]});

        payload={"F",232'd0}; block_cmd(0,1);
        for(int i=0;i<1576;i+=30) begin
            integer n;
            n=i==1560?16:30;
            block_cmd(1,n);
            for(int j=0;j<n;j++) if(payload[(n-j)*8-1-:8]!==maps[i+j]) $fatal(1,"map %d",i+j);
        end
        $display("PASS JTAG mailbox, prediction, displays, all logits and 1576 map bytes");
        $finish;
    end
endmodule
