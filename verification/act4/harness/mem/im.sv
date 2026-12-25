// HARNESS COPY of im.sv: identical behaviour (combinational read, pc[..:2] word index),
// 2 MiB, zero-filled, image path from +hex=.  Simulation only.
module im(input logic [31:0] pc, output logic [31:0] instruction);
    logic [31:0] imem [0:524287];
    string f;
    initial begin
        foreach (imem[i]) imem[i] = 32'h0;
        if (!$value$plusargs("hex=%s", f)) f = "test.hex";
        $readmemh(f, imem);
    end
    assign instruction = imem[pc[20:2]];
endmodule
