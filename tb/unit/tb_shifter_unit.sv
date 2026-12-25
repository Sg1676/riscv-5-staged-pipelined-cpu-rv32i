`timescale 1ns / 1ps
// tb_shifter_unit: Self-checking testbench for shifter_unit.



module tb_shifter_unit;

    logic [31:0] a;
    logic [4:0]  shamt;
    logic [2:0]  op;
    logic [31:0] y;

    logic [31:0] expected;
    integer errors = 0;
    integer k;

    shifter_unit dut (.a(a), .shamt(shamt), .op(op), .y(y));

    // reference rotate functions
    function [31:0] ref_ror(input [31:0] val, input [4:0] n);
        ref_ror = (n == 0) ? val : ((val >> n) | (val << (32 - n)));
    endfunction
    function [31:0] ref_rol(input [31:0] val, input [4:0] n);
        ref_rol = (n == 0) ? val : ((val << n) | (val >> (32 - n)));
    endfunction

    task run_test(input [31:0] ta, input [4:0] tsh, input [2:0] top);
        begin
            a = ta; shamt = tsh; op = top;
            #1;
            case (top)
                3'b000: expected = ta << tsh;                 // SLL
                3'b001: expected = ta >> tsh;                 // SRL
                3'b010: expected = $signed(ta) >>> tsh;       // SRA
                3'b011: expected = ref_ror(ta, tsh);          // ROR
                3'b100: expected = ref_rol(ta, tsh);          // ROL
                default: expected = ta << tsh;
            endcase
            if (y !== expected) begin
                errors = errors + 1;
                $display("FAIL: a=%h shamt=%0d op=%b | got=%h exp=%h",
                          ta, tsh, top, y, expected);
            end
        end
    endtask

    initial begin
        // directed cases across all ops
        run_test(32'h00000001, 5'd4,  3'b000);  // SLL
        run_test(32'h80000000, 5'd4,  3'b001);  // SRL
        run_test(32'h80000000, 5'd4,  3'b010);  // SRA, negative, sign-extends
        run_test(32'h0000000F, 5'd4,  3'b010);  // SRA, positive
        run_test(32'h12345678, 5'd8,  3'b011);  // ROR
        run_test(32'h12345678, 5'd8,  3'b100);  // ROL
        run_test(32'hDEADBEEF, 5'd0,  3'b000);  // shift by 0
        run_test(32'hDEADBEEF, 5'd0,  3'b011);  // rotate by 0
        run_test(32'hFFFFFFFF, 5'd31, 3'b000);  // max shift left
        run_test(32'hFFFFFFFF, 5'd31, 3'b001);  // max shift right

        // randomized across all operations
        for (k = 0; k < 5000; k = k + 1) begin
            run_test($random, $random & 5'h1F, ($random % 5));
        end

        if (errors == 0)
            $display("ALL TESTS PASSED");
        else
            $display("TOTAL FAILURES: %0d", errors);
        $finish;
    end

endmodule
