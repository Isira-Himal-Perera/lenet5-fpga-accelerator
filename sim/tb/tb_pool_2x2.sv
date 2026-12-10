
`timescale 1ns/1ps

module tb_pool_2x2;

    localparam DATA_W = 8;
    localparam IMG_W  = 28;
    localparam IMG_H  = 28;
    localparam OUT_W  = IMG_W / 2;
    localparam OUT_H  = IMG_H / 2;

    logic clk = 0;
    logic rst_n;
    logic valid_in;
    logic [DATA_W-1:0] pixel_in;
    logic [DATA_W-1:0] pixel_out;
    logic valid_out;

    logic [DATA_W-1:0] frame [0:IMG_H-1][0:IMG_W-1];

    int r, c;
    int errors = 0;
    int out_count = 0;

    logic [DATA_W-1:0] expected;

    // DUT
    pool_2x2 #(
        .DATA_W(DATA_W),
        .IMG_W(IMG_W),
        .IMG_H(IMG_H)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .valid_in(valid_in),
        .pixel_in(pixel_in),
        .pixel_out(pixel_out),
        .valid_out(valid_out)
    );

    // 100 MHz clock
    always #5 clk = ~clk;

    // Test
    initial begin

        rst_n = 0;
        valid_in = 0;
        pixel_in = 0;

        // Generate input image
        for (r = 0; r < IMG_H; r++) begin
            for (c = 0; c < IMG_W; c++) begin
                frame[r][c] = (r * 17 + c * 29 + 13) & 8'hFF;
            end
        end

        // Reset
        repeat (3) @(posedge clk);
        @(negedge clk);
        rst_n = 1;

        // Send image pixels
        for (r = 0; r < IMG_H; r++) begin
            for (c = 0; c < IMG_W; c++) begin

                @(negedge clk);
                valid_in = 1;
                pixel_in = frame[r][c];

                @(posedge clk);
                #1;

                // Check pooled output
                if (valid_out) begin

                    // Calculate expected maximum
                    expected = frame[2*(out_count/OUT_W)]
                                     [2*(out_count%OUT_W)];

                    if (frame[2*(out_count/OUT_W)]
                             [2*(out_count%OUT_W)+1] > expected)
                        expected = frame[2*(out_count/OUT_W)]
                                         [2*(out_count%OUT_W)+1];

                    if (frame[2*(out_count/OUT_W)+1]
                             [2*(out_count%OUT_W)] > expected)
                        expected = frame[2*(out_count/OUT_W)+1]
                                         [2*(out_count%OUT_W)];

                    if (frame[2*(out_count/OUT_W)+1]
                             [2*(out_count%OUT_W)+1] > expected)
                        expected = frame[2*(out_count/OUT_W)+1]
                                         [2*(out_count%OUT_W)+1];

                    if (pixel_out !== expected) begin
                        $display(
                            "[FAIL] Output %0d: got=%0d expected=%0d",
                            out_count, pixel_out, expected
                        );
                        errors++;
                    end

                    out_count++;
                end
            end
        end

        // Stop input
        @(negedge clk);
        valid_in = 0;
        pixel_in = 0;

        @(posedge clk);
        #1;

        // Final verification
        $display("--------------------------------");
        $display("Expected outputs : %0d", OUT_W * OUT_H);
        $display("Actual outputs   : %0d", out_count);
        $display("Errors           : %0d", errors);

        if (out_count != OUT_W * OUT_H) begin
            $display("[FAIL] Incorrect output count");
            errors++;
        end

        if (errors == 0)
            $display("[PASS] 2x2 Max Pooling Verification Successful!");
        else
            $display("[FAIL] Verification Failed!");

        $display("--------------------------------");

        $finish;
    end

endmodule
