`timescale 1ns / 1ps
// combine_cell: Kogge-Stone prefix combine (black) cell.


module combine_cell(g_upper,g_lower,p_upper,p_lower,p_out,g_out);
input logic g_upper,g_lower,p_upper,p_lower;
output logic g_out,p_out;
assign g_out = g_upper | (g_lower&p_upper);
assign p_out = p_upper&p_lower;
endmodule
