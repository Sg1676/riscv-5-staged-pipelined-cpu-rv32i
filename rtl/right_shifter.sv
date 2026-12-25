`timescale 1ns / 1ps
// right_shifter: Logical / arithmetic right shifter.


module right_shifter (
    input  logic [31:0] a,
    input  logic [4:0]  shamt,
    input  logic        arith,      // 0 = logical (SRL), 1 = arithmetic (SRA)
    output logic [31:0] y
);
    
logic [31:0] srl_result, sra_result;

assign srl_result = a >> shamt;
assign sra_result = $signed(a) >>> shamt;

assign y = arith ? sra_result : srl_result;
endmodule
