// Warm-start single-frame latency from first header byte through last result byte.
// Valid for V15 and V16. No inspection payload or simulated cable delay.
logic [8191:0] image_bits;
logic [319:0] expected_scores;
logic [511:0] reply_bits;
integer vectors, label, tick=0, sent_at, total=0, hits=0, count=0;
always @(posedge clk) tick<=tick+1;
initial begin
    repeat(4) @(negedge clk);
    rst_n=1;
    repeat(11500) @(negedge clk);
    vectors=$fopen("vectors.log","r");
    if(!vectors) $fatal(1,"Generate vectors with mnist16.py");
    while($fscanf(vectors,"%h %h %d",image_bits,expected_scores,label)==3) begin
        sent_at=tick;
        send(1); send(0); send(0);
        send(count[0]); send(0); send(0);
        for(integer i=0;i<1024;i++) send(image_bits[8*i+:8]);
        tr=1;
        for(integer i=0;i<64;i++) begin
            while(!tv) @(negedge clk);
            reply_bits[i*8+:8]=tx;
            @(negedge clk);
        end
        tr=0;
        if(reply_bits[351:32]!==expected_scores || reply_bits[447:416]!=={31'd0,count[0]})
            $fatal(1,"Score or slot mismatch at %0d",count);
        if(label>=0) begin
            hits+=reply_bits[31:0]==label;
            total+=tick-sent_at;
        end
        count++;
    end
    if(count!=116) $fatal(1,"Incomplete vectors %0d",count);
    $display("PASS 116 score vectors, MNIST %0d/100, mean byte-interface cycles %0.2f",hits,total/100.0);
    $finish;
end
initial begin #100000000; $fatal; end
