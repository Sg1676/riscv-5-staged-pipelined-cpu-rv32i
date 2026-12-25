// riscv-formal wrapper for the 5-stage RV32I core (verification copy datapath_top_rvfi).
//
// Instruction words and load data are FREE values chosen by the solver every cycle, so every
// possible instruction sequence and memory content is explored.
//
// ASSUMPTIONS (the core has no trap logic; RISC-V requires a trap in these cases, and the core
// is only claimed correct for programs that avoid them -- same scope as the ACT4 configuration):
//   A1  conditional branches and JAL have offsets that keep the target 4-byte aligned
//   A2  loads/stores are naturally aligned (LH/LHU/SH: 2-byte, LW/SW: 4-byte)
//   A3  JALR targets ((rs1 + imm) & ~1) are 4-byte aligned
// A2 and A3 are stated on ARCHITECTURAL values (instruction bits + source register value), not on
// the core's internal signals, so a core that computed a wrong address cannot hide behind them.
module rvfi_wrapper (
	input clock,
	input reset,
	`RVFI_OUTPUTS
);
	(* keep *) `rvformal_rand_reg [31:0] imem_rdata;
	(* keep *) `rvformal_rand_reg [31:0] dmem_rdata;

	(* keep *) wire [31:0] imem_addr;
	(* keep *) wire [31:0] dmem_addr;
	(* keep *) wire [ 3:0] dmem_wmask;
	(* keep *) wire [31:0] dmem_wdata;

	datapath_top_rvfi uut (
		.clk        (clock),
		.rst        (reset),
		.imem_addr  (imem_addr),
		.imem_rdata (imem_rdata),
		.dmem_rdata (dmem_rdata),
		.dmem_addr  (dmem_addr),
		.dmem_wmask (dmem_wmask),
		.dmem_wdata (dmem_wdata),
		`RVFI_CONN
	);

	// A1: B-type imm[1] is instruction bit 8, J-type imm[1] is instruction bit 21
	always @* begin
		if (imem_rdata[6:0] == 7'b1100011) assume (imem_rdata[8]  == 1'b0);
		if (imem_rdata[6:0] == 7'b1101111) assume (imem_rdata[21] == 1'b0);
	end

	// A2, A3: evaluated on each retired instruction from its architectural operands
	wire [6:0]  op     = rvfi_insn[6:0];
	wire        is_ld  = (op == 7'b0000011);
	wire        is_st  = (op == 7'b0100011);
	wire        is_jr  = (op == 7'b1100111);
	wire [31:0] imm_i  = {{20{rvfi_insn[31]}}, rvfi_insn[31:20]};
	wire [31:0] imm_s  = {{20{rvfi_insn[31]}}, rvfi_insn[31:25], rvfi_insn[11:7]};
	wire [31:0] ea     = rvfi_rs1_rdata + (is_st ? imm_s : imm_i);
	wire [1:0]  sz     = rvfi_insn[13:12];
	wire        mis_mem  = (is_ld || is_st) && ((sz == 2'b01 && ea[0]) || (sz[1] && ea[1:0] != 2'b00));
	wire [31:0] jtarget  = (rvfi_rs1_rdata + imm_i) & ~32'd1;
	wire        mis_jalr = is_jr && jtarget[1];

	always @* begin
		if (!reset && rvfi_valid) begin
			assume (!mis_mem);
			assume (!mis_jalr);
		end
	end
endmodule
