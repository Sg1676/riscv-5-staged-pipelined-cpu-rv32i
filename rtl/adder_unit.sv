`timescale 1ns / 1ps
// adder_unit: 32-bit adder/subtractor on the Kogge-Stone adder; produces the N, Z, C, V flags.


module adder_unit (
    input  logic [31:0] a,
    input  logic [31:0] b,
    input  logic        sub,
    output logic [31:0] result,
    output logic        N,
    output logic        Z,
    output logic        C,
    output logic        V
);

    logic [31:0] b_mod;
    logic        cout;

    
    assign b_mod = b ^ {32{sub}};

    
    kogge_stone_32 u_add (
        .a(a),
        .b(b_mod),
        .cin(sub),
        .sum(result),
        .cout(cout)
    );

    
    assign N = result[31];
    assign Z = ~|result;
    assign C = cout;
    assign V = (a[31] == b_mod[31]) & (result[31] != a[31]);

endmodule