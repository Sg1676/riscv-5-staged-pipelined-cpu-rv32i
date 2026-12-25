// HARNESS COPY of the FIXED dm.sv: identical logic, but 2 MiB, zero-filled and preloaded
// from +hex= (unified code+data image, as the tests need).  Simulation only.
module dm(input logic clk, input logic memwrite, input logic memread,
          input logic [2:0] funct3,
          input logic [31:0] address, input logic [31:0] write_data,
          output logic [31:0] read_data);
logic [31:0] dmem [0:524287];
string f;
initial begin
    foreach (dmem[i]) dmem[i] = 32'h0;
    if (!$value$plusargs("hex=%s", f)) f = "test.hex";
    $readmemh(f, dmem);
end
// ---- stores: SB / SH write only their byte lanes, SW writes the word ----
always_ff @(posedge clk) begin
    if (memwrite) begin
        case (funct3[1:0])
            2'b00: case (address[1:0])                                     // SB
                2'b00: dmem[address[20:2]][7:0]   <= write_data[7:0];
                2'b01: dmem[address[20:2]][15:8]  <= write_data[7:0];
                2'b10: dmem[address[20:2]][23:16] <= write_data[7:0];
                2'b11: dmem[address[20:2]][31:24] <= write_data[7:0];
            endcase
            2'b01: if (address[1]) dmem[address[20:2]][31:16] <= write_data[15:0];   // SH
                   else            dmem[address[20:2]][15:0]  <= write_data[15:0];
            default: dmem[address[20:2]] <= write_data;                               // SW
        endcase
    end
end
// ---- loads: pick the byte / halfword and sign- or zero-extend ----
logic [31:0] word; logic [7:0] b; logic [15:0] h;
assign word = dmem[address[20:2]];
assign b = word >> (8*address[1:0]);
assign h = address[1] ? word[31:16] : word[15:0];
always_comb case (funct3)
    3'b000:  read_data = {{24{b[7]}}, b};    // LB
    3'b001:  read_data = {{16{h[15]}}, h};   // LH
    3'b100:  read_data = {24'b0, b};         // LBU
    3'b101:  read_data = {16'b0, h};         // LHU
    default: read_data = word;               // LW
endcase
endmodule
