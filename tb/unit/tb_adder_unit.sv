`timescale 1ns / 1ps
// tb_adder_unit: Self-checking testbench for adder_unit.




module tb_adder_unit;

    logic [31:0] a;
    logic [31:0] b;
    logic        sub;

    logic [31:0] result;
    logic        N, Z, C, V;

    integer errors = 0;
    integer k;

    // golden reference signals
    logic [32:0] ref_full;     // 33-bit to capture carry
    logic [31:0] ref_result;
    logic        ref_N, ref_Z, ref_C, ref_V;
    logic signed [32:0] sa, sb_signed, ref_signed;

    adder_unit dut (
        .a(a), .b(b), .sub(sub),
        .result(result), .N(N), .Z(Z), .C(C), .V(V)
    );

    task run_test(input [31:0] ta, input [31:0] tb_in, input tsub);
        begin
            a = ta; b = tb_in; sub = tsub;
            #1;

            // result and carry reference: a + (b XOR sub-mask) + sub
            ref_full   = ta + (tb_in ^ {32{tsub}}) + tsub;
            ref_result = ref_full[31:0];
            ref_C      = ref_full[32];

            // N: sign bit of result
            ref_N = ref_result[31];

            // Z: result all zero
            ref_Z = (ref_result == 32'b0);

            // V: signed overflow via wide signed arithmetic
            sa         = $signed(ta);
            sb_signed  = tsub ? -$signed(tb_in) : $signed(tb_in);
            ref_signed = sa + sb_signed;
            ref_V = (ref_signed[31] != ref_signed[32]);  // sign extension mismatch = overflow

            // check result
            if (result !== ref_result) begin
                errors = errors + 1;
                $display("FAIL result: a=%h b=%h sub=%b | got=%h exp=%h",
                          ta, tb_in, tsub, result, ref_result);
            end
            // check flags
            if (N !== ref_N) begin
                errors = errors + 1;
                $display("FAIL N: a=%h b=%h sub=%b | got=%b exp=%b", ta, tb_in, tsub, N, ref_N);
            end
            if (Z !== ref_Z) begin
                errors = errors + 1;
                $display("FAIL Z: a=%h b=%h sub=%b | got=%b exp=%b", ta, tb_in, tsub, Z, ref_Z);
            end
            if (C !== ref_C) begin
                errors = errors + 1;
                $display("FAIL C: a=%h b=%h sub=%b | got=%b exp=%b", ta, tb_in, tsub, C, ref_C);
            end
            if (V !== ref_V) begin
                errors = errors + 1;
                $display("FAIL V: a=%h b=%h sub=%b | got=%b exp=%b", ta, tb_in, tsub, V, ref_V);
            end
        end
    endtask

    initial begin
        // ===== ADD directed cases =====
        run_test(32'h00000000, 32'h00000000, 1'b0);  // 0 + 0
        run_test(32'h00000005, 32'h00000003, 1'b0);  // small add
        run_test(32'h7FFFFFFF, 32'h00000001, 1'b0);  // pos overflow: V should be 1
        run_test(32'hFFFFFFFF, 32'h00000001, 1'b0);  // carry out, result 0
        run_test(32'h80000000, 32'h80000000, 1'b0);  // neg overflow: V should be 1

        // ===== SUB directed cases =====
        run_test(32'h00000005, 32'h00000005, 1'b1);  // a - a = 0, Z should be 1
        run_test(32'h00000003, 32'h00000005, 1'b1);  // small - large = negative
        run_test(32'h00000005, 32'h00000003, 1'b1);  // large - small = positive
        run_test(32'h80000000, 32'h00000001, 1'b1);  // overflow on subtract
        run_test(32'h7FFFFFFF, 32'hFFFFFFFF, 1'b1);  // 7FFF.. - (-1), overflow

        // ===== random testing, both add and subtract =====
        for (k = 0; k < 2000; k = k + 1) begin
            run_test($random, $random, $random & 1'b1);
        end

        if (errors == 0)
            $display("ALL TESTS PASSED");
        else
            $display("TOTAL FAILURES: %0d", errors);

        $finish;
    end

endmodule
