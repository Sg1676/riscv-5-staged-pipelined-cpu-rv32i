`timescale 1ns / 1ps
// pc: Program counter register (synchronous reset to 0).


module pc(input logic clk,input rst,input logic [31:0] pc_next,output logic [31:0] pc);
always_ff @(posedge clk)
if(rst)
 pc <= 32'b0;
 else
    pc<= pc_next;
endmodule
