`timescale 1ns / 1ps
// wallace_red: Partial-product summation for mult8x8.


module wallace_red(input logic [15:0] rows [4],output logic [15:0] product);
assign product = $signed(rows[0])+$signed(rows[1])+$signed(rows[2])+$signed(rows[3]);

    
endmodule
