`timescale 1ns / 1ps
// forwarding: Forwarding unit: selects EX/MEM or MEM/WB results for the EX-stage operands.

module forwarding_unit(
    input  logic [4:0] rs1_addr_ex, rs2_addr_ex,
    input  logic [4:0] rd_addr_mem, rd_addr_wb,
    input  logic       regwrite_mem, regwrite_wb,
    output logic [1:0] forwardA, forwardB
);
    always_comb begin
        forwardA = 2'b00;
        forwardB = 2'b00;
        if (regwrite_mem && rd_addr_mem != 0 && rd_addr_mem == rs1_addr_ex)
            forwardA = 2'b10;
        else if (regwrite_wb && rd_addr_wb != 0 && rd_addr_wb == rs1_addr_ex)
            forwardA = 2'b01;
        if (regwrite_mem && rd_addr_mem != 0 && rd_addr_mem == rs2_addr_ex)
            forwardB = 2'b10;
        else if (regwrite_wb && rd_addr_wb != 0 && rd_addr_wb == rs2_addr_ex)
            forwardB = 2'b01;
    end
endmodule