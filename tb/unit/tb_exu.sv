`timescale 1ns / 1ps
// tb_exu: Self-checking testbench for the execution unit (exu) against a golden model.


// =============================================================================
// tb_exu.sv
// Self-checking testbench for exu_top.
//
// Verifies (result, flags=NZCV, zero) against a golden reference model for:
//   alu_op 00 = force ADD
//   alu_op 01 = force SUB (branch path)
//   alu_op 10 = R/I-type, decoded by funct3/funct7b5
//   alu_op 11 = DOTPROD
//
// Two contracts enforced (see notes at top of each golden function):
//   1. flags/zero ALWAYS reflect the adder (a +/- b per adder_sub), regardless
//      of which functional unit's result is selected.
//   2. DOTPROD is checked against correct SIGNED semantics. Negative-byte
//      vectors will expose any missing sign-extension in the lane summation.
// =============================================================================
// =============================================================================
// tb_exu.sv
// Self-checking testbench for exu_top.
//
// Verifies (result, flags=NZCV, zero) against a golden reference model for:
//   alu_op 00 = force ADD
//   alu_op 01 = force SUB (branch path)
//   alu_op 10 = R/I-type, decoded by funct3/funct7b5
//   alu_op 11 = DOTPROD
//
// Two contracts enforced (see notes at top of each golden function):
//   1. flags/zero ALWAYS reflect the adder (a +/- b per adder_sub), regardless
//      of which functional unit's result is selected.
//   2. DOTPROD is checked against correct SIGNED semantics. Negative-byte
//      vectors will expose any missing sign-extension in the lane summation.
// =============================================================================
`timescale 1ns/1ps

module tb_exu;

    // ---- ALUop encodings (match alu_control) --------------------------------
    localparam logic [1:0] OP_ADD = 2'b00;
    localparam logic [1:0] OP_SUB = 2'b01;
    localparam logic [1:0] OP_FUN = 2'b10;
    localparam logic [1:0] OP_DOT = 2'b11;

    // ---- DUT I/O ------------------------------------------------------------
    logic [31:0] a, b;
    logic [1:0]  alu_op;
    logic [2:0]  funct3;
    logic        funct7b5;
    logic [31:0] result;
    logic [3:0]  flags;     // {N, Z, C, V}
    logic        zero;

    exu dut (
        .a(a), .b(b), .alu_op(alu_op), .funct3(funct3), .funct7b5(funct7b5),
        .result(result), .flags(flags), .zero(zero)
    );

    int errors = 0;
    int checks = 0;

    // ---- golden adder : mirrors adder_unit's flag contract ------------------
    //   b_mod = b ^ {32{sub}};  {C,result} = a + b_mod + sub
    //   N=result[31]  Z=(result==0)  C=carry-out  V=signed overflow (uses b_mod sign)
    function automatic void g_adder (
        input  logic [31:0] x, y,
        input  logic        sub,
        output logic [31:0] r,
        output logic [3:0]  f,
        output logic        z
    );
        logic [31:0] ymod;
        logic [32:0] sum;
        logic        n, zz, c, v;
        ymod = y ^ {32{sub}};
        sum  = {1'b0, x} + {1'b0, ymod} + sub;
        r    = sum[31:0];
        n    = r[31];
        zz   = (r == 32'b0);
        c    = sum[32];
        v    = (x[31] == ymod[31]) && (r[31] != x[31]);
        f    = {n, zz, c, v};
        z    = zz;
    endfunction

    // ---- golden DOTPROD : correct signed dot product of four 8-bit lanes ----
    function automatic logic [31:0] g_dot (input logic [31:0] x, y);
        logic signed [7:0]  xa [4];
        logic signed [7:0]  yb [4];
        logic signed [31:0] acc;
        xa[0] = x[7:0];   xa[1] = x[15:8];  xa[2] = x[23:16]; xa[3] = x[31:24];
        yb[0] = y[7:0];   yb[1] = y[15:8];  yb[2] = y[23:16]; yb[3] = y[31:24];
        acc = 0;
        for (int i = 0; i < 4; i++) acc += xa[i] * yb[i];
        return acc;
    endfunction

    // ---- expected selected result -------------------------------------------
    function automatic logic [31:0] g_result (
        input logic [31:0] x, y,
        input logic [1:0]  op,
        input logic [2:0]  f3,
        input logic        f7
    );
        case (op)
            OP_ADD: return x + y;
            OP_SUB: return x - y;
            OP_DOT: return g_dot(x, y);
            OP_FUN: begin
                case (f3)
                    3'b000: return f7 ? (x - y) : (x + y);
                    3'b001: return x << y[4:0];
                    3'b010: return ($signed(x) <  $signed(y)) ? 32'd1 : 32'd0;
                    3'b011: return (x < y)                    ? 32'd1 : 32'd0;
                    3'b100: return x ^ y;
                    3'b101: begin
                        if (f7) return $signed(x) >>> y[4:0];  // SRA (arithmetic, sign-fill)
                        else    return x >> y[4:0];            // SRL (logical, zero-fill)
                    end
                    3'b110: return x | y;
                    3'b111: return x & y;
                    default: return x + y;
                endcase
            end
            default: return x + y;
        endcase
    endfunction

    // ---- expected adder_sub (drives golden flags) ---------------------------
    function automatic logic g_sub (input logic [1:0] op, input logic [2:0] f3, input logic f7);
        case (op)
            OP_SUB:  return 1'b1;
            OP_FUN:  return (f3 == 3'b000) ? f7 : 1'b0;
            default: return 1'b0;   // OP_ADD, OP_DOT
        endcase
    endfunction

    // ---- one stimulus + check -----------------------------------------------
    task automatic do_check (
        input logic [31:0] x, y,
        input logic [1:0]  op,
        input logic [2:0]  f3,
        input logic        f7,
        input string       tag
    );
        logic [31:0] er, dummy_r;
        logic [3:0]  ef;
        logic        ez;

        a = x;  b = y;  alu_op = op;  funct3 = f3;  funct7b5 = f7;
        #1;     // settle combinational logic

        er = g_result(x, y, op, f3, f7);
        g_adder(x, y, g_sub(op, f3, f7), dummy_r, ef, ez);

        checks++;
        if (result !== er || flags !== ef || zero !== ez) begin
            errors++;
            $display("FAIL [%-5s] a=%h b=%h op=%b f3=%b f7=%b", tag, x, y, op, f3, f7);
            if (result !== er) $display("        result : exp=%h got=%h", er, result);
            if (flags  !== ef) $display("        flags  : exp=%b got=%b  (N Z C V)", ef, flags);
            if (zero   !== ez) $display("        zero   : exp=%b got=%b", ez, zero);
        end
    endtask

    // ---- random value with edge-case bias -----------------------------------
    function automatic logic [31:0] rv ();
        case ($urandom_range(0, 9))
            0:       return 32'h0000_0000;
            1:       return 32'hFFFF_FFFF;
            2:       return 32'h7FFF_FFFF;   // INT_MAX
            3:       return 32'h8000_0000;   // INT_MIN
            4:       return 32'h0000_0001;
            5:       return 32'hFFFF_FFFE;   // -2
            default: return $urandom;
        endcase
    endfunction

    // =========================================================================
    initial begin
        // ---------------- DIRECTED : adder ----------------
        do_check(32'd5,          32'd3,          OP_ADD, 3'bxxx, 1'b0, "ADD");        // 8
        do_check(32'hFFFF_FFFF,  32'd1,          OP_ADD, 3'bxxx, 1'b0, "ADDc");       // carry, zero
        do_check(32'h7FFF_FFFF,  32'd1,          OP_ADD, 3'bxxx, 1'b0, "ADDov");      // signed overflow
        do_check(32'd5,          32'd5,          OP_SUB, 3'bxxx, 1'b0, "SUB0");       // zero
        do_check(32'd3,          32'd5,          OP_SUB, 3'bxxx, 1'b0, "SUBneg");     // negative

        // ---------------- DIRECTED : R/I-type ----------------
        do_check(32'd10,         32'd20,         OP_FUN, 3'b000, 1'b0, "rADD");
        do_check(32'd20,         32'd10,         OP_FUN, 3'b000, 1'b1, "rSUB");
        do_check(32'h0000_00FF,  32'd4,          OP_FUN, 3'b001, 1'b0, "SLL");
        do_check(32'h0000_00FF,  32'd0,          OP_FUN, 3'b001, 1'b0, "SLL0");
        do_check(32'h8000_0000,  32'd31,         OP_FUN, 3'b001, 1'b0, "SLL31");
        do_check(32'hFFFF_FFFF,  32'd0,          OP_FUN, 3'b010, 1'b0, "SLT-1<0");    // -1<0 -> 1
        do_check(32'd0,          32'hFFFF_FFFF,  OP_FUN, 3'b010, 1'b0, "SLT0<-1");    // 0<-1 -> 0
        do_check(32'hFFFF_FFFF,  32'd0,          OP_FUN, 3'b011, 1'b0, "SLTU");       // huge<0 -> 0
        do_check(32'd0,          32'd1,          OP_FUN, 3'b011, 1'b0, "SLTU01");     // 0<1 -> 1
        do_check(32'hAAAA_AAAA,  32'h5555_5555,  OP_FUN, 3'b100, 1'b0, "XOR");
        do_check(32'h8000_0000,  32'd4,          OP_FUN, 3'b101, 1'b0, "SRL");
        do_check(32'h8000_0000,  32'd4,          OP_FUN, 3'b101, 1'b1, "SRA");        // sign fill
        do_check(32'hAAAA_0000,  32'h0000_5555,  OP_FUN, 3'b110, 1'b0, "OR");
        do_check(32'hAAAA_FFFF,  32'h5555_FFFF,  OP_FUN, 3'b111, 1'b0, "AND");

        // ---------------- DIRECTED : DOTPROD ----------------
        do_check(32'h01010101,   32'h01010101,   OP_DOT, 3'bxxx, 1'b0, "DOT1s");      // 1+1+1+1 = 4
        do_check(32'h00000000,   32'hFFFFFFFF,   OP_DOT, 3'bxxx, 1'b0, "DOT0");       // 0
        do_check(32'h02020202,   32'h03030303,   OP_DOT, 3'bxxx, 1'b0, "DOTpos");     // 6*4 = 24
        do_check(32'hFFFFFFFF,   32'h01010101,   OP_DOT, 3'bxxx, 1'b0, "DOTneg");     // (-1)*1 *4 = -4
        do_check(32'h80808080,   32'h01010101,   OP_DOT, 3'bxxx, 1'b0, "DOTmin");     // (-128)*1 *4
        do_check(32'h7F7F7F7F,   32'h7F7F7F7F,   OP_DOT, 3'bxxx, 1'b0, "DOTmax");     // 127*127 *4

        // ---------------- RANDOM SWEEP ----------------
        for (int i = 0; i < 50000; i++) begin
            logic [1:0] rop;
            logic [2:0] rf3;
            logic       rf7;
            case ($urandom_range(0, 12))
                0:  begin rop = OP_ADD; rf3 = $urandom; rf7 = $urandom;       end
                1:  begin rop = OP_SUB; rf3 = $urandom; rf7 = $urandom;       end
                2:  begin rop = OP_DOT; rf3 = $urandom; rf7 = $urandom;       end
                3:  begin rop = OP_FUN; rf3 = 3'b000;   rf7 = 1'b0;           end // ADD
                4:  begin rop = OP_FUN; rf3 = 3'b000;   rf7 = 1'b1;           end // SUB
                5:  begin rop = OP_FUN; rf3 = 3'b001;   rf7 = $urandom;       end // SLL
                6:  begin rop = OP_FUN; rf3 = 3'b010;   rf7 = $urandom;       end // SLT
                7:  begin rop = OP_FUN; rf3 = 3'b011;   rf7 = $urandom;       end // SLTU
                8:  begin rop = OP_FUN; rf3 = 3'b100;   rf7 = $urandom;       end // XOR
                9:  begin rop = OP_FUN; rf3 = 3'b101;   rf7 = 1'b0;           end // SRL
                10: begin rop = OP_FUN; rf3 = 3'b101;   rf7 = 1'b1;           end // SRA
                11: begin rop = OP_FUN; rf3 = 3'b110;   rf7 = $urandom;       end // OR
                12: begin rop = OP_FUN; rf3 = 3'b111;   rf7 = $urandom;       end // AND
            endcase
            do_check(rv(), rv(), rop, rf3, rf7, "rand");
        end

        // ---------------- SUMMARY ----------------
        $display("--------------------------------------------------");
        if (errors == 0)
            $display("PASS : all %0d checks passed.", checks);
        else
            $display("FAIL : %0d of %0d checks failed.", errors, checks);
        $display("--------------------------------------------------");
        $finish;
    end

endmodule
