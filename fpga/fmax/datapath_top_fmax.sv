`timescale 1ns / 1ps
// datapath_top_fmax: measurement-only copy of rtl/datapath_top.sv for Fmax (see fmax.tcl):
// adds the wb_data output and an instruction-memory write port; pipeline logic unchanged.


module datapath_top_fmax(input logic clk,rst,
  input logic imem_we, input logic [6:0] imem_waddr, input logic [31:0] imem_wdata,
  output logic [31:0] wb_data);   // FMAX-ONLY ports
logic [31:0] pc;
logic [31:0] pc_next;
logic [31:0] pc_plus4;
logic [31:0] instruction;
// FIX 5: signals used before their declaration further down (illegal in SV; xsim rejects it)
logic stall, flush;
logic [31:0] forward_a_val, forward_b_val;
assign pc_plus4 = pc+4;
pc l1(.clk(clk),.rst(rst),.pc_next(pc_next),.pc(pc));
im_fmax l2(.clk(clk),.we(imem_we),.waddr(imem_waddr),.wdata(imem_wdata),.pc(pc),.instruction(instruction));
logic [31:0] instruction_id,pc_id,pc_plus4_id;
always_ff @(posedge clk)begin
if(rst) begin
instruction_id<=32'h00000013;
pc_id<=0;
pc_plus4_id<=0;
end else if(flush) begin
instruction_id<=32'h00000013;
pc_id<=0;
pc_plus4_id<=0;
end else if(!stall) begin
instruction_id<=instruction;
pc_id<=pc;
pc_plus4_id<=pc_plus4;
end
end
logic [6:0]opcode;logic [2:0] funct3;logic funct7b5;
logic [4:0] rs1_addr,rs2_addr,rd_addr;

assign opcode = instruction_id[6:0];
assign funct7b5 = (opcode == 7'b0110011) ||
                  ((opcode == 7'b0010011) && (funct3 == 3'b101))
                  ? instruction_id[30] : 1'b0;
assign funct3 = instruction_id[14:12];
assign rs1_addr = instruction_id[19:15];
assign rs2_addr = instruction_id[24:20];
assign rd_addr = instruction_id[11:7];
logic signed [31:0] imm;
immgen l3(.instruction(instruction_id),.imm(imm));
logic regwrite,alusrc,memread,branch,jump,memwrite,memtoreg;
logic [1:0] aluop;
cd l4(.opcode(opcode),.regwrite(regwrite),.alusrc(alusrc),.memread(memread),.branch(branch)
,.jump(jump),.memwrite(memwrite),.memtoreg(memtoreg),.aluop(aluop));
logic [31:0] write_data;
logic        regwrite_wb;   // FIX 5: declared before first use (xsim VRFC 10-2938); was at the MEM/WB register
logic [4:0]  rd_addr_wb;    // FIX 5
logic [31:0] rs1_data,rs2_data;
logic [31:0] rs1_data_raw, rs2_data_raw;
reg_file l5(.rad1(rs1_addr),.rad2(rs2_addr),.wd(write_data),.clk(clk),.regwrite(regwrite_wb)
,.rdad(rd_addr_wb),.rd1(rs1_data_raw),.rd2(rs2_data_raw));
assign rs1_data = (regwrite_wb && rd_addr_wb != 0 && rd_addr_wb == rs1_addr) ? write_data : rs1_data_raw;
assign rs2_data = (regwrite_wb && rd_addr_wb != 0 && rd_addr_wb == rs2_addr) ? write_data : rs2_data_raw;

logic [31:0] alu_b;

logic is_auipc, is_lui, is_jal, is_jalr, is_load;
assign is_auipc = (opcode == 7'b0010111);
assign is_lui   = (opcode == 7'b0110111);
assign is_jal   = (opcode == 7'b1101111);
assign is_jalr  = (opcode == 7'b1100111);
assign is_load  = (opcode == 7'b0000011);
logic [31:0] alu_a;

// ---- ID/EX pipeline register ----
logic alusrc_ex, regwrite_ex, memread_ex, memwrite_ex, memtoreg_ex, branch_ex, jump_ex;
logic is_auipc_ex, is_lui_ex, is_jal_ex, is_jalr_ex, is_load_ex;
logic [1:0] aluop_ex;
logic [31:0] rs1_data_ex, rs2_data_ex, imm_ex;
logic [2:0] funct3_ex;
logic funct7b5_ex;
logic [4:0] rd_addr_ex;
logic [31:0] pc_ex, pc_plus4_ex;
logic [4:0] rs1_addr_ex, rs2_addr_ex;

always_ff @(posedge clk) begin
    if (rst ||stall || flush) begin
        regwrite_ex  <= 0;
        memread_ex   <= 0;
        memwrite_ex  <= 0;
        memtoreg_ex  <= 0;
        branch_ex    <= 0;
        jump_ex      <= 0;
        is_auipc_ex  <= 0;
        is_lui_ex    <= 0;
        is_jal_ex    <= 0;
        is_jalr_ex   <= 0;
        is_load_ex   <= 0;
    end else begin
        alusrc_ex    <= alusrc;
        regwrite_ex  <= regwrite;
        memread_ex   <= memread;
        memwrite_ex  <= memwrite;
        memtoreg_ex  <= memtoreg;
        branch_ex    <= branch;
        jump_ex      <= jump;
        is_auipc_ex  <= is_auipc;
        is_lui_ex    <= is_lui;
        is_jal_ex    <= is_jal;
        is_jalr_ex   <= is_jalr;
        is_load_ex   <= is_load;
        aluop_ex     <= aluop;
        rs1_data_ex  <= rs1_data;
        rs2_data_ex  <= rs2_data;
        imm_ex       <= imm;
        funct3_ex    <= funct3;
        funct7b5_ex  <= funct7b5;
        rd_addr_ex   <= rd_addr;
        pc_ex        <= pc_id;
        pc_plus4_ex  <= pc_plus4_id;
        rs1_addr_ex  <= rs1_addr;
        rs2_addr_ex  <= rs2_addr;
    end
end
assign stall = memread_ex && (rd_addr_ex != 0) &&
               ((rd_addr_ex == rs1_addr) || (rd_addr_ex == rs2_addr));
 

logic [31:0] alu_result;
logic [3:0]  flags;
logic        zero;
exu l6(.a(alu_a), .b(alu_b), .alu_op(aluop_ex), .funct3(funct3_ex), .funct7b5(funct7b5_ex),
       .result(alu_result), .flags(flags), .zero(zero));
logic branch_taken;
branch_unit l7(.funct3(funct3_ex),.N(flags[3]),.Z(flags[2]),.C(flags[1]),.V(flags[0])
,.branch_taken(branch_taken));
logic pcsrc;
assign pcsrc = branch_ex&branch_taken;
assign flush = pcsrc | is_jal_ex | is_jalr_ex;
// ---- EX/MEM pipeline register ----
logic regwrite_mem, memread_mem, memwrite_mem, memtoreg_mem;
logic is_lui_mem, is_jal_mem, is_jalr_mem;
logic [31:0] alu_result_mem, rs2_data_mem, imm_mem, pc_plus4_mem;
logic [4:0] rd_addr_mem;
logic [2:0] funct3_mem;   // FIX 4: size/sign of the memory access
always_ff @(posedge clk) begin
    if (rst) begin
        regwrite_mem <= 0;
        memread_mem  <= 0;
        memwrite_mem <= 0;
        memtoreg_mem <= 0;
        is_lui_mem   <= 0;
        is_jal_mem   <= 0;
        is_jalr_mem  <= 0;
    end else begin
        regwrite_mem   <= regwrite_ex;
        memread_mem    <= memread_ex;
        memwrite_mem   <= memwrite_ex;
        memtoreg_mem   <= memtoreg_ex;
        is_lui_mem     <= is_lui_ex;
        is_jal_mem     <= is_jal_ex;
        is_jalr_mem    <= is_jalr_ex;
        alu_result_mem <= alu_result;
        rs2_data_mem   <= forward_b_val;   // FIX 1: store data must be forwarded
        imm_mem        <= imm_ex;
        pc_plus4_mem   <= pc_plus4_ex;
        rd_addr_mem    <= rd_addr_ex;
        funct3_mem     <= funct3_ex;
    end
end
logic [31:0] mem_read_data;
dm l8(.clk(clk), .memwrite(memwrite_mem), .memread(memread_mem), .funct3(funct3_mem),
      .address(alu_result_mem), .write_data(rs2_data_mem),
      .read_data(mem_read_data));
      // ---- MEM/WB pipeline register ----
logic memtoreg_wb;          // FIX 5: regwrite_wb / rd_addr_wb now declared above
logic is_lui_wb, is_jal_wb, is_jalr_wb;
logic [31:0] alu_result_wb, mem_read_data_wb, imm_wb, pc_plus4_wb;
always_ff @(posedge clk) begin
    if (rst) begin
        regwrite_wb <= 0;
        memtoreg_wb <= 0;
        is_lui_wb   <= 0;
        is_jal_wb   <= 0;
        is_jalr_wb  <= 0;
    end else begin
        regwrite_wb      <= regwrite_mem;
        memtoreg_wb      <= memtoreg_mem;
        is_lui_wb        <= is_lui_mem;
        is_jal_wb        <= is_jal_mem;
        is_jalr_wb       <= is_jalr_mem;
        alu_result_wb    <= alu_result_mem;
        mem_read_data_wb <= mem_read_data;
        imm_wb           <= imm_mem;
        pc_plus4_wb      <= pc_plus4_mem;
        rd_addr_wb       <= rd_addr_mem;
    end
end
assign write_data = is_lui_wb?imm_wb:
                    (is_jal_wb|is_jalr_wb)?pc_plus4_wb:
                    memtoreg_wb?mem_read_data_wb:alu_result_wb;
logic [31:0] branch_target ;logic [31:0] jalr_target;
assign branch_target = pc_ex+imm_ex;
assign jalr_target = (forward_a_val+imm_ex)&~32'b1;   // FIX 3: use forwarded rs1
assign pc_next = stall ? pc :
                 is_jalr_ex?jalr_target:
                 (pcsrc|is_jal_ex)?branch_target:pc_plus4;
 
 logic [1:0] forwardA, forwardB;
forwarding_unit l9(.rs1_addr_ex(rs1_addr_ex), .rs2_addr_ex(rs2_addr_ex),
                   .rd_addr_mem(rd_addr_mem), .rd_addr_wb(rd_addr_wb),
                   .regwrite_mem(regwrite_mem), .regwrite_wb(regwrite_wb),
                   .forwardA(forwardA), .forwardB(forwardB));

assign forward_a_val = (forwardA==2'b10)?alu_result_mem:(forwardA==2'b01)?write_data:rs1_data_ex;
assign forward_b_val = (forwardB==2'b10)?alu_result_mem:(forwardB==2'b01)?write_data:rs2_data_ex;

assign alu_b = alusrc_ex ? imm_ex : forward_b_val;
assign alu_a = is_auipc_ex ? pc_ex : is_lui_ex ? 32'b0 : forward_a_val;   // FIX 2: LUI -> alu_result = imm
assign wb_data = write_data;   // FMAX-ONLY: keep logic observable

endmodule

