`timescale 1ns / 1ps
// im: Instruction memory (128 x 32-bit, combinational read).

module im #(parameter string INIT_FILE = "program.hex")   // one 32-bit word per line ($readmemh)
          (input logic [31:0] pc, output logic [31:0] instruction);
    logic [31:0] imem [127:0];
    initial $readmemh(INIT_FILE, imem);
    assign instruction = imem[pc[8:2]];
endmodule
