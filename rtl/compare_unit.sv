`timescale 1ns / 1ps
// compare_unit: Set-less-than comparator (SLT / SLTU).


module compare_unit(input logic [31:0] a,input logic[31:0] b,input logic op,output logic y);
logic lt,slt;
assign lt = a<b;
assign slt = $signed(a)<$signed(b);
assign y = op?slt:lt;
endmodule
