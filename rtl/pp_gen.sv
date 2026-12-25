`timescale 1ns / 1ps
// pp_gen: Booth partial-product selector (0, +-M, +-2M).


module pp_gen(input logic signed [7:0]  M,input logic neg,two,one,output logic [9:0] out);
logic signed [9:0] Mext;
assign Mext = {{2{M[7]}}, M};
logic [9:0] M1;
logic [9:0]  M2;
assign M1 = Mext;
assign M2 = Mext<<1;
logic [9:0] chosen;
assign chosen = two?M2:one?M1:10'b0;
logic [9:0] outn;
assign outn = ~chosen +1'b1;
assign out  = neg?outn:chosen;

endmodule
