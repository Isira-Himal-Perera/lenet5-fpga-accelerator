module tb_core;
    bit clk=0, rst_n=0,we=0,start=0;
    always #1 clk=!clk;
    logic [9:0] addr;
    logic [7:0] pixel,debug_data;
    logic [10:0] debug_addr;
    wire ready,done;
    wire [3:0] digit;
    wire [319:0] scores;
    logic [7:0] image[0:1023], maps[0:1575];
    logic [31:0] expected[0:9];
    core dut(.*,.image_we(we),.image_addr(addr),.image_data(pixel),.logits(scores));
    function automatic logic [3:0] expected_digit(input logic [31:0] values[0:9]);
        logic [3:0] best;
        best=0;
        for(int j=1;j<10;j++) if($signed(values[j])>$signed(values[best])) best=j;
        return best;
    endfunction
    initial begin
        repeat(3) @(negedge clk);
        rst_n=1;
        for(integer n=0;n<10;n++) begin
            integer cycles;
            $readmemh($sformatf("../sw/export/input_img_%0d.hex",n),image);
            $readmemh($sformatf("vectors/maps%0d.hex",n),maps);
            $readmemh($sformatf("vectors/scores%0d.hex",n),expected);
            for(integer i=0;i<1024;i++) begin
                @(negedge clk); we=1; addr=i; pixel=image[i];
            end
            @(negedge clk); we=0; start=1;
            @(negedge clk); start=0; cycles=0;
            while(!done && cycles<100000) begin @(negedge clk); cycles++; end
            if(digit!==expected_digit(expected)) $fatal(1,"Argmax mismatch");
            if(done && cycles!=3441) $fatal(1,"Cycle regression %d",cycles);
            if(!done) $fatal(1,"Timeout %0d",n);
            for(integer i=0;i<10;i++) if(scores[i*32+:32]!==expected[i])
                $fatal(1,"Score image %0d class %0d: %h vs %h",n,i,scores[i*32+:32],expected[i]);
            for(integer i=0;i<1576;i++) begin
                debug_addr=i; repeat(2) @(negedge clk);
                if(debug_data!==maps[i]) $fatal(1,"Map %0d offset %0d",n,i);
            end
            $display("PASS image %0d digit %0d cycles %0d",n,digit,cycles);
        end
        $finish;
    end
    // Independently verify every issued address against the spatial-major stream.
    always @(posedge clk) begin
        if(rst_n && dut.fc1_engine.issue) begin
            if(dut.a3[4:0] !== dut.fc1_engine.term/16 ||
               dut.a3[8:5] !== dut.fc1_engine.term%16)
                $fatal(1,"FC1 address mismatch at term %d",dut.fc1_engine.term);
        end
    end
endmodule
