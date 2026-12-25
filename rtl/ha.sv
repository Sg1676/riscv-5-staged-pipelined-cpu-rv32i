`timescale 1ns / 1ps
// ha: 1-bit half adder.


module ha(input logic a,input logic b,output logic s,output logic cout);
assign s=a^b;
assign cout=a&b;
endmodule
