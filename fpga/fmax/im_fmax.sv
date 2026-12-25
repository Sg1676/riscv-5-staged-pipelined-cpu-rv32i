// FMAX-ONLY copy of im.sv: same 128-word combinational-read memory, plus a write port
// so synthesis cannot constant-fold a fixed program into the decoder.
module im_fmax(input logic clk, input logic we, input logic [6:0] waddr, input logic [31:0] wdata,
               input logic [31:0] pc, output logic [31:0] instruction);
    logic [31:0] imem [127:0];
    always_ff @(posedge clk) if (we) imem[waddr] <= wdata;
    assign instruction = imem[pc[8:2]];
endmodule
