`timescale 1ns/1ps
module tb_hex;
    bit clk=0, rst_n=0, valid=0;
    logic [3:0] digit;
    wire [6:0] seg;
    logic [6:0] lit [0:9]='{7'h3f,7'h06,7'h5b,7'h4f,7'h66,7'h6d,7'h7d,7'h07,7'h7f,7'h6f};
    logic [6:0] expected;
    prediction_display dut(clk,rst_n,valid,digit,seg);
    always #10 clk=!clk;
    initial begin
        @(negedge clk);
        if(seg!==7'h3f) $fatal(1,"reset");
        rst_n=1;
        for(int i=0;i<16;i++) begin
            digit=i[3:0]; valid=1;
            expected=i<10 ? ~lit[i] : 7'h7f;
            @(negedge clk);
            if(seg!==expected) $fatal(1,"digit %d",i);
            valid=0; digit=8;
            repeat(3) @(negedge clk);
            if(seg!==expected) $fatal(1,"hold %d",i);
        end
        $display("PASS HEX0 digits 0-9, invalid codes, reset and hold");
        $finish;
    end
endmodule
