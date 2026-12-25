`timescale 1ns / 1ps
// tb_kogge_stone_32: Self-checking testbench for kogge_stone_32.




module tb_kogge_stone_32;

    // DUT inputs
    logic [31:0] a;
    logic [31:0] b;
    logic        cin;

    // DUT outputs
    logic [31:0] sum;
    logic        cout;

    // golden reference - 33 bits to capture carry out
    logic [32:0] expected;

    // error counter
    integer errors = 0;

    // instantiate the design under test
    kogge_stone_32 dut (
        .a(a),
        .b(b),
        .cin(cin),
        .sum(sum),
        .cout(cout)
    );

    // task to run one test and check it
    task run_test(input [31:0] ta, input [31:0] tb_in, input tcin);
        begin
            a   = ta;
            b   = tb_in;
            cin = tcin;
            #1;  // let combinational logic settle
            expected = ta + tb_in + tcin;
            if ({cout, sum} !== expected) begin
                errors = errors + 1;
                $display("FAIL: a=%h b=%h cin=%b | got cout=%b sum=%h | expected=%h",
                          ta, tb_in, tcin, cout, sum, expected);
            end else begin
                $display("PASS: a=%h b=%h cin=%b | sum=%h cout=%b",
                          ta, tb_in, tcin, sum, cout);
            end
        end
    endtask

    integer k;

    initial begin
        // directed corner cases
        run_test(32'h00000000, 32'h00000000, 1'b0);  // zero + zero
        run_test(32'hFFFFFFFF, 32'h00000001, 1'b0);  // full carry ripple
        run_test(32'hFFFFFFFF, 32'hFFFFFFFF, 1'b0);  // max + max
        run_test(32'h00000000, 32'h00000000, 1'b1);  // cin only
        run_test(32'hFFFFFFFF, 32'h00000000, 1'b1);  // all ones + cin
        run_test(32'h7FFFFFFF, 32'h00000001, 1'b0);  // signed overflow boundary
        run_test(32'h12345678, 32'h9ABCDEF0, 1'b0);  // arbitrary
        run_test(32'hAAAAAAAA, 32'h55555555, 1'b0);  // alternating bits

        // randomized testing
        for (k = 0; k < 1000; k = k + 1) begin
            run_test($random, $random, $random & 1'b1);
        end

        // summary
        if (errors == 0)
            $display("ALL TESTS PASSED");
        else
            $display("TOTAL FAILURES: %0d", errors);

        $finish;
    end

endmodule
