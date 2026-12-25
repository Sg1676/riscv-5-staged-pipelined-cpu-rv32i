`timescale 1ns/1ps
// Exhaustive check of mult8x8 (all 65,536 signed pairs) and a random check of DOTPROD through
// the real exu (alu_op = 2'b11), against the simulator's own signed multiply.
module tb_dotprod_unit;
    logic signed [7:0] M, B;
    logic [15:0] product;
    mult8x8 u_mul (.M(M), .B(B), .product(product));

    logic [31:0] wa, wb, result;
    logic [3:0]  flags;
    logic        zero;
    exu u_exu (.a(wa), .b(wb), .alu_op(2'b11), .funct3(3'b000), .funct7b5(1'b0),
               .result(result), .flags(flags), .zero(zero));

    int errors = 0, checks = 0;
    int exp;
    logic signed [7:0] la, lb;
    initial begin
        for (int i = -128; i < 128; i++)
            for (int j = -128; j < 128; j++) begin
                M = i; B = j; #1;
                checks++;
                if ($signed(product) !== 16'(i * j)) begin
                    if (errors < 10) $display("MULT MISMATCH %0d * %0d: got %0d", i, j, $signed(product));
                    errors++;
                end
            end
        for (int t = 0; t < 200000; t++) begin
            exp = 0;
            for (int k = 0; k < 4; k++) begin
                la = (t < 16) ? ((t & 1) ? -8'sd128 : 8'sd127) : 8'($urandom);
                lb = (t < 16) ? ((t & 2) ? -8'sd128 : 8'sd127) : 8'($urandom);
                wa[8*k +: 8] = la;
                wb[8*k +: 8] = lb;
                exp += la * lb;
            end
            #1;
            checks++;
            if ($signed(result) !== exp) begin
                if (errors < 20) $display("DOT MISMATCH t=%0d a=%08x b=%08x: got %0d exp %0d", t, wa, wb, $signed(result), exp);
                errors++;
            end
        end
        $display("UNIT_RESULT checks=%0d errors=%0d", checks, errors);
        $finish;
    end
endmodule
