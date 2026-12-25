// FORMAL-VERIFICATION COPY of the fixed dm.sv.
// The byte-lane store logic and the load select/extend logic are IDENTICAL to dm.sv.
// Only the storage array is replaced by ports, so the formal tool can supply any memory
// contents (ext_rdata is a free value chosen by the solver) and observe every write.
module dm_rvfi(input  logic        clk, input logic memwrite, input logic memread,
               input  logic [2:0]  funct3,
               input  logic [31:0] address, input logic [31:0] write_data,
               output logic [31:0] read_data,
               // memory side (replaces "logic [31:0] dmem [127:0]")
               input  logic [31:0] ext_rdata,      // the word at {address[31:2],2'b00}
               output logic [3:0]  ext_wmask,      // byte lanes written this cycle
               output logic [31:0] ext_wdata);     // lane-positioned write data
// ---- stores: SB / SH write only their byte lanes, SW writes the word (same as dm.sv) ----
always_comb begin
    ext_wmask = 4'b0000;
    ext_wdata = 32'h0;
    if (memwrite) begin
        case (funct3[1:0])
            2'b00: case (address[1:0])                                     // SB
                2'b00: begin ext_wmask = 4'b0001; ext_wdata[7:0]   = write_data[7:0]; end
                2'b01: begin ext_wmask = 4'b0010; ext_wdata[15:8]  = write_data[7:0]; end
                2'b10: begin ext_wmask = 4'b0100; ext_wdata[23:16] = write_data[7:0]; end
                2'b11: begin ext_wmask = 4'b1000; ext_wdata[31:24] = write_data[7:0]; end
            endcase
            2'b01: if (address[1]) begin ext_wmask = 4'b1100; ext_wdata[31:16] = write_data[15:0]; end  // SH
                   else            begin ext_wmask = 4'b0011; ext_wdata[15:0]  = write_data[15:0]; end
            default: begin ext_wmask = 4'b1111; ext_wdata = write_data; end                            // SW
        endcase
    end
end
// ---- loads: pick the byte / halfword and sign- or zero-extend (same as dm.sv) ----
logic [31:0] word; logic [7:0] b; logic [15:0] h;
assign word = ext_rdata;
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
