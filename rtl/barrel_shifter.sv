`timescale 1ns / 1ps
// barrel_shifter: Logarithmic (5-stage) left barrel shifter.


module barrel_shifter(input logic [31:0] a,input logic [4:0] shamt,output logic [31:0]y );
logic [31:0] s0,s1,s2,s3;
assign s0 = shamt[0]?(a<<1):a;
assign s1 = shamt[1]?(s0<<2):s0;
assign s2 = shamt[2]?(s1<<4):s1;
assign s3 = shamt[3]?(s2<<8):s2;
assign y = shamt[4]?(s3<<16):s3;

endmodule
