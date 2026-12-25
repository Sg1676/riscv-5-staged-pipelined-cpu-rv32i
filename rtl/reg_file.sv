`timescale 1ns / 1ps
// reg_file: 32 x 32-bit register file, 2 read ports, 1 write port, x0 hardwired to zero.


module reg_file(input logic [4:0] rad1,input logic [4:0] rad2,input logic [31:0] wd,input logic clk,
input logic regwrite,input logic [4:0] rdad,output logic [31:0] rd1,rd2);
logic [31:0] regarray [31:0];
always_ff @(posedge clk)
if(regwrite && rdad != 0)
    regarray[rdad]<=wd;
 assign rd1 = (rad1 == 0) ? 0 : regarray[rad1];
assign rd2 = (rad2 == 0) ? 0 : regarray[rad2];
endmodule
