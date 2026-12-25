`timescale 1ns / 1ps
// kogge_stone_32: 32-bit Kogge-Stone parallel-prefix adder.


module kogge_stone_32(input logic [31:0] a,input logic [31:0] b,input logic cin,
output logic [31:0] sum,output logic cout);
logic [31:0] G[0:5];
logic [31:0] P[0:5];

genvar i;
generate
for(i=0;i<32;i=i+1)begin: preproc
gp_cell l1(.a(a[i]),.b(b[i]),.g(G[0][i]),.p(P[0][i]));
end
endgenerate 
generate 
    for(i=0;i<32;i=i+1)begin : stage1
        if(i>=1) begin
        combine_cell c1(.g_upper(G[0][i]),.g_lower(G[0][i-1]),.p_upper(P[0][i]),.p_lower(P[0][i-1]),.g_out(G[1][i]),.p_out(P[1][i]));
        end else begin
            assign G[1][i]=G[0][i];
            assign P[1][i]=P[0][i];
            end
            end
            endgenerate 
 generate 
    for(i=0;i<32;i=i+1)begin : stage2
        if(i>=2) begin
        combine_cell c2(.g_upper(G[1][i]),.g_lower(G[1][i-2]),.p_upper(P[1][i]),.p_lower(P[1][i-2]),.g_out(G[2][i]),.p_out(P[2][i]));
        end else begin
            assign G[2][i]=G[1][i];
            assign P[2][i]=P[1][i];
            end
            end
            endgenerate 
  generate 
    for(i=0;i<32;i=i+1)begin : stage3
        if(i>=4) begin
        combine_cell c3(.g_upper(G[2][i]),.g_lower(G[2][i-4]),.p_upper(P[2][i]),.p_lower(P[2][i-4]),.g_out(G[3][i]),.p_out(P[3][i]));
        end else begin
            assign G[3][i]=G[2][i];
            assign P[3][i]=P[2][i];
            end
            end
            endgenerate 
  generate 
    for(i=0;i<32;i=i+1)begin : stage4
        if(i>=8) begin
        combine_cell c4(.g_upper(G[3][i]),.g_lower(G[3][i-8]),.p_upper(P[3][i]),.p_lower(P[3][i-8]),.g_out(G[4][i]),.p_out(P[4][i]));
        end else begin
            assign G[4][i]=G[3][i];
            assign P[4][i]=P[3][i];
            end
            end
            endgenerate 
 generate 
    for(i=0;i<32;i=i+1)begin : stage5
        if(i>=16) begin
        combine_cell c5(.g_upper(G[4][i]),.g_lower(G[4][i-16]),.p_upper(P[4][i]),.p_lower(P[4][i-16]),.g_out(G[5][i]),.p_out(P[5][i]));
        end else begin
            assign G[5][i]=G[4][i];
            assign P[5][i]=P[4][i];
            end
            end
            endgenerate 
 logic [32:0] carry;
assign carry[0] = cin;
generate
for(i=1;i<=32;i=i+1)begin: forloop
   assign carry[i] = G[5][i-1] | (P[5][i-1]&cin);
   end
   endgenerate
   generate
   for(i=0;i<32;i=i+1)begin: sum_gen
   assign sum[i] = P[0][i] ^ carry[i];
   end
  endgenerate 
  assign cout=carry[32];
   endmodule
