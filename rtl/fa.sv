`timescale 1ns / 1ps
// fa: 1-bit full adder.


module fa(input logic a,b,cin,output logic s,cout);
assign cout = a&b|b&cin|a&cin;
assign s = a^b^cin;
endmodule
