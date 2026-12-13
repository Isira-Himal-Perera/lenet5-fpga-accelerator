`timescale 1ns/1ps
module tb_argmax;
    bit clk;
    logic [319:0] scores;
    wire [3:0] winner;
    argmax10 dut(clk,scores,winner);
    always #5 clk=~clk;
    integer n,i,expected;
    initial begin
        for(n=0;n<1012;n=n+1) begin
            @(negedge clk);
            for(i=0;i<10;i=i+1) begin
                if(n==0) scores[i*32+:32]=32'h80000000;
                else if(n==1) scores[i*32+:32]=(i==3 || i==9) ? -1 : -2;
                else if(n<12) scores[i*32+:32]=i==n-2 ? 32'h7fffffff : 32'h80000000;
                else scores[i*32+:32]=$urandom;
            end
            expected=0;
            for(i=1;i<10;i=i+1)
                if($signed(scores[i*32+:32])>$signed(scores[expected*32+:32])) expected=i;
            repeat(3) @(posedge clk);
            #1;
            if(winner!==expected[3:0]) $fatal(1,"case %0d got %0d expected %0d",n,winner,expected);
        end
        $display("PASS 1012 signed argmax cases including ties and extreme values");
        $finish;
    end
endmodule
