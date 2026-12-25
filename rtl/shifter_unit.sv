`timescale 1ns / 1ps
// shifter_unit: Shifter: SLL / SRL / SRA (also contains ROR / ROL, not used by RV32I).


module shifter_unit(input logic [31:0] a,input logic[4:0] shamt,input logic [2:0] op,output logic[31:0] y );
logic [4:0] shamt_comp;
assign shamt_comp = 5'd0 - shamt;
logic[31:0] ls_comp;
barrel_shifter l1(.a(a),.shamt(shamt_comp),.y(ls_comp));
logic[31:0] rs_comp;
right_shifter r1(.a(a),.shamt(shamt_comp),.arith(1'b0),.y(rs_comp));
logic[31:0] ls;
barrel_shifter l2(.a(a),.shamt(shamt),.y(ls));
logic[31:0] rs;
logic arith;
assign arith = (op== 3'b010);
right_shifter r2(.a(a),.shamt(shamt),.arith(arith),.y(rs));
logic [31:0] ror,rol;
assign ror = rs | ls_comp;
assign rol = ls | rs_comp;
always_comb begin
case(op)
    3'b000: y = ls;
    3'b001: y = rs;
    3'b010: y = rs;
    3'b011: y=ror;
    3'b100: y=rol;
    default y=ls;
    endcase
    end


endmodule
