`timescale 1ns / 1ps
// cd: Main control decoder: opcode -> pipeline control signals.


module cd(input logic [6:0] opcode , output logic regwrite,alusrc,memread,memwrite,memtoreg,branch
,jump,output logic [1:0] aluop);
always_comb begin
regwrite=0;alusrc=0;memread=0;memwrite=0;memtoreg=0;
branch=0;jump=0;aluop=2'b00;
case(opcode)
    7'b0110011: begin
    regwrite = 1;
    aluop = 2'b10;
    end
    7'b0010011: begin
    regwrite = 1;
    alusrc = 1;
    aluop = 2'b10;
    end
    7'b0000011: begin
    regwrite = 1;
    alusrc = 1;
    memread = 1;
    memtoreg = 1;
    aluop = 2'b00;
    end
    7'b0100011: begin
    alusrc = 1;
    memwrite = 1;
    aluop = 2'b00;
    end
    7'b1100011: begin
    branch = 1;
    aluop = 2'b01;
    end
    7'b0110111: begin
  regwrite = 1;
  alusrc = 1;
  aluop = 2'b00;   
end
7'b0010111: begin
  regwrite = 1;
  alusrc = 1;
  aluop = 2'b00;
end
7'b1101111: begin
  regwrite = 1;
  jump = 1;
end
7'b1100111: begin
  regwrite = 1;
  jump = 1;
  alusrc = 1;
end
7'b0001011: begin      // DOTPROD (custom-0)
    regwrite = 1;
    aluop    = 2'b11;
end
endcase
end
endmodule
