`timescale 1ns / 1ps
// logic_unit: Bitwise logic unit (AND / OR / XOR).


module logic_unit(input logic [31:0] a,input logic [31:0] b,input logic [2:0] cb,output logic[31:0] y);

always_comb begin
case(cb)
    3'b000:y=a&b;
    3'b001:y=a^b;
    3'b010:y=a|b;
    default y=a&b;
    endcase
    end


endmodule
