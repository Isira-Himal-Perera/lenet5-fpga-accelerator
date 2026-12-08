`timescale 1ns/1ps

module tb_mac;
    localparam int DATA_W = 8;
    localparam int ACC_W  = 32;

    logic                    clk;
    logic                    rst_n;
    logic                    clear_acc;
    logic                    valid_in;
    logic [DATA_W-1:0]       a_in;
    logic [DATA_W-1:0]       b_in;
    logic signed [ACC_W-1:0] acc_out;
    logic                    valid_out;

    mac #(
        .DATA_W(DATA_W),
        .ACC_W(ACC_W),
        .SIGNED_A(1'b0),
        .SIGNED_B(1'b1)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .clear_acc(clear_acc),
        .valid_in(valid_in),
        .a_in(a_in),
        .b_in(b_in),
        .acc_out(acc_out),
        .valid_out(valid_out)
    );

    // 10 ns clock period (posedge at 5, 15, 25, ...)
    initial clk = 1'b0;
    always #5 clk = ~clk;

    longint            expected_acc;
    int                errors;
    int                i;
    bit                clr_r;
    bit                vld_r;
    logic [7:0]        a_r;
    int                b_rand_int;
    logic signed [7:0] b_r;

    task automatic apply_and_check(
        input bit                clr,
        input bit                vld,
        input logic [7:0]        a_val,
        input logic signed [7:0] b_val
    );
        longint a_ext_val;
        longint b_ext_val;
        begin
            // Compute expected result for this clock edge
            a_ext_val = $unsigned(a_val);
            b_ext_val = $signed(b_val);

            if (clr)
                expected_acc = vld ? (a_ext_val * b_ext_val) : 64'sd0;
            else if (vld)
                expected_acc = expected_acc + (a_ext_val * b_ext_val);

            // Drive stimulus cleanly after previous posedge
            @(negedge clk);
            clear_acc = clr;
            valid_in  = vld;
            a_in      = a_val;
            b_in      = b_val;

            // Wait for active posedge where DUT registers the operation
            @(posedge clk);
            #1;

            if (acc_out !== ACC_W'(expected_acc)) begin
                $display("[FAIL] t=%0t | clr=%0b vld=%0b a=%0d b=%0d | got=%0d exp=%0d",
                         $time, clr, vld, $unsigned(a_val), $signed(b_val), acc_out, ACC_W'(expected_acc));
                errors++;
            end
        end
    endtask

    initial begin
        errors = 0;
        expected_acc = 64'sd0;
        rst_n = 1'b0;
        clear_acc = 1'b0;
        valid_in = 1'b0;
        a_in = '0;
        b_in = '0;

        repeat (3) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;

        // Directed sequence
        apply_and_check(1'b1, 1'b1, 8'd10,  -8'sd3);   // -30
        apply_and_check(1'b0, 1'b1, 8'd20,   8'sd4);   // -30 + 80 = 50
        apply_and_check(1'b0, 1'b0, 8'd255, -8'sd128); // gated (valid_in=0) -> 50
        apply_and_check(1'b0, 1'b1, 8'd100, -8'sd2);   // 50 - 200 = -150
        apply_and_check(1'b1, 1'b1, 8'd50,   8'sd6);   // clear + 300 = 300

        // Randomized stress test
        for (i = 0; i < 200; i++) begin
            clr_r = ($urandom_range(0, 19) == 0);
            vld_r = ($urandom_range(0, 4) != 0);
            a_r = logic'($urandom_range(0, 255));
            b_rand_int = $urandom_range(0, 255) - 128;
            b_r = b_rand_int[7:0];
            apply_and_check(clr_r, vld_r, a_r, b_r);
        end

        @(negedge clk);
        valid_in = 1'b0;
        clear_acc = 1'b0;

        if (errors == 0)
            $display("[PASS] All MAC checks passed!");
        else
            $display("[FAIL] Completed with %0d error(s).", errors);

        $finish;
    end

endmodule