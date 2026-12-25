`timescale 1ns / 1ps
// branch_unit: Branch condition evaluation (BEQ/BNE/BLT/BGE/BLTU/BGEU) from the adder flags.


module branch_unit(input logic [2:0] funct3,input logic Z,N,C,V,output logic branch_taken);
always_comb
case(funct3)
    3'b000 : branch_taken = Z;   //beq
    3'b001 : branch_taken = ~Z;  //bne
    3'b100 : branch_taken = N^V; //blt
    3'b101 : branch_taken = ~(N^V); //bge
    3'b110 : branch_taken = ~C; //bltu
    3'b111 : branch_taken = C; //bgeu
    default: branch_taken = 1'b0;
    endcase
endmodule
