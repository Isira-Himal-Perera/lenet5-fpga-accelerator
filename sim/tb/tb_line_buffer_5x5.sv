
`timescale 1ns/1ps

module tb_line_buffer_5x5;

    localparam DATA_W = 8;
    localparam IMG_W  = 32;
    localparam IMG_H  = 32;

    logic clk = 0;
    logic rst_n;
    logic valid_in;
    logic [DATA_W-1:0] pixel_in;

    logic [DATA_W-1:0] win_out [0:4][0:4];
    logic window_valid;

    logic [DATA_W-1:0] frame [0:IMG_H-1][0:IMG_W-1];

    int valid_count = 0;
    int errors = 0;

    int r, c, dr, dc;
    int base_r, base_c;

    // DUT
    line_buffer_5x5 #(
        .DATA_W(DATA_W),
        .IMG_W(IMG_W)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .valid_in(valid_in),
        .pixel_in(pixel_in),
        .win_out(win_out),
        .window_valid(window_valid)
    );

    // 100 MHz clock
    always #5 clk = ~clk;

    initial begin

        rst_n = 0;
        valid_in = 0;
        pixel_in = 0;

        // Generate test image
        for (r = 0; r < IMG_H; r++) begin
            for (c = 0; c < IMG_W; c++) begin
                frame[r][c] = (r * 11 + c * 3 + 7) & 8'hFF;
            end
        end

        // Reset
        repeat (3) @(posedge clk);
        @(negedge clk);
        rst_n = 1;

        // Send image pixels
        for (r = 0; r < IMG_H; r++) begin
            for (c = 0; c < IMG_W; c++) begin

                // Insert an invalid cycle occasionally
                if (((r * IMG_W + c) % 19) == 0 &&
                    (r != 0 || c != 0)) begin

                    @(negedge clk);
                    valid_in = 0;
                    pixel_in = 8'hEE;

                    @(posedge clk);
                    #1;

                    if (window_valid) begin
                        $display("[FAIL] window_valid during invalid cycle");
                        errors++;
                    end
                end

                // Send pixel
                @(negedge clk);
                valid_in = 1;
                pixel_in = frame[r][c];

                @(posedge clk);
                #1;

                // Check output window
                if (window_valid) begin

                    valid_count++;

                    base_r = r - 4;
                    base_c = c - 4;

                    if (base_r < 0 || base_c < 0 ||
                        base_r >= IMG_H-4 || base_c >= IMG_W-4) begin

                        $display("[FAIL] Invalid window position (%0d,%0d)", r, c);
                        errors++;

                    end else begin

                        for (dr = 0; dr < 5; dr++) begin
                            for (dc = 0; dc < 5; dc++) begin

                                if (win_out[dr][dc] !==
                                    frame[base_r+dr][base_c+dc]) begin

                                    $display(
                                        "[FAIL] Window (%0d,%0d), element [%0d][%0d]: got=%0h expected=%0h",
                                        base_r, base_c, dr, dc,
                                        win_out[dr][dc],
                                        frame[base_r+dr][base_c+dc]
                                    );

                                    errors++;

                                end
                            end
                        end
                    end
                end
            end
        end

        // Stop input
        @(negedge clk);
        valid_in = 0;
        pixel_in = 0;

        @(posedge clk);
        #1;

        // Final results
        $display("--------------------------------");
        $display("Valid windows : %0d", valid_count);
        $display("Errors        : %0d", errors);

        if (valid_count != 784) begin
            $display("[FAIL] Expected 784 windows");
            errors++;
        end

        if (errors == 0)
            $display("[PASS] 5x5 Line Buffer Verification Successful!");
        else
            $display("[FAIL] Verification Failed!");

        $display("--------------------------------");

        $finish;
    end

endmodule
