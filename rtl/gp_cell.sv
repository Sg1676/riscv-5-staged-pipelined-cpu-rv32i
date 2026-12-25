`timescale 1ns / 1ps
// gp_cell: Kogge-Stone generate/propagate (pre-processing) cell.


module gp_cell(a,b,g,p );
input logic a,b;
output logic g,p;
assign g = a&b;
assign p = a^b;
endmodule
