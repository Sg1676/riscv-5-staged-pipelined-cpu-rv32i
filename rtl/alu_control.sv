`timescale 1ns / 1ps
// alu_control: ALU control: decodes ALUop / funct3 / funct7[5] into execution-unit controls.


// =============================================================================
// alu_control.sv
// Two-level ALU control decoder for the RV32I + DOTPROD execution unit.
//
// Translates (alu_op, funct3, funct7b5) from the main decoder into the
// per-unit control signals and the result-MUX select used by exu_top.
//
// All functional units compute every cycle; this block only decides which
// result is selected and how each unit should behave.
// =============================================================================
module alu_control (
    input  logic [1:0] alu_op,        // from main decoder
    input  logic [2:0] funct3,        // instr[14:12]
    input  logic       funct7b5,      // instr[30] : ADD/SUB and SRL/SRA discriminator

    output logic [1:0] alu_sel,       // result-MUX select (encoding below)
    output logic       use_dotprod,   // overrides alu_sel, picks the DOTPROD result
    output logic       adder_sub,     // 1 = subtract (adder_unit.sub)
    output logic [2:0] shift_op,      // shifter_unit.op
    output logic [2:0] logic_cb,      // logic_unit.cb  (translated, NOT funct3)
    output logic       cmp_signed     // compare_unit.op : 1 = SLT (signed), 0 = SLTU
);

    // ---- result-select encoding (MUST match the MUX in exu_top) -------------
    localparam logic [1:0] SEL_ADDER = 2'b00;
    localparam logic [1:0] SEL_LOGIC = 2'b01;
    localparam logic [1:0] SEL_SHIFT = 2'b10;
    localparam logic [1:0] SEL_CMP   = 2'b11;
    // DOTPROD is reached via use_dotprod, not through alu_sel.

    // ---- shifter_unit.op encoding -------------------------------------------
    localparam logic [2:0] SH_SLL = 3'b000;
    localparam logic [2:0] SH_SRL = 3'b001;
    localparam logic [2:0] SH_SRA = 3'b010;

    // ---- logic_unit.cb encoding (its internal codes, not RV32I funct3) ------
    localparam logic [2:0] CB_AND = 3'b000;
    localparam logic [2:0] CB_XOR = 3'b001;
    localparam logic [2:0] CB_OR  = 3'b010;

    // ---- ALUop from the main decoder ----------------------------------------
    localparam logic [1:0] OP_ADD     = 2'b00; // loads / stores / jumps : force add
    localparam logic [1:0] OP_SUB     = 2'b01; // branches               : force subtract (flags)
    localparam logic [1:0] OP_FUNCT   = 2'b10; // R/I-type ALU           : decode funct3/funct7b5
    localparam logic [1:0] OP_DOTPROD = 2'b11; // custom DOTPROD

    always_comb begin
        // Safe defaults -> no latches.
        alu_sel     = SEL_ADDER;
        use_dotprod = 1'b0;
        adder_sub   = 1'b0;
        shift_op    = SH_SLL;
        logic_cb    = CB_AND;
        cmp_signed  = 1'b0;

        unique case (alu_op)

            OP_ADD: begin
                alu_sel   = SEL_ADDER;
                adder_sub = 1'b0;
            end

            OP_SUB: begin
                alu_sel   = SEL_ADDER;  // result usually unused; flags drive the branch unit
                adder_sub = 1'b1;
            end

            OP_DOTPROD: begin
                use_dotprod = 1'b1;
            end

            OP_FUNCT: begin
                unique case (funct3)

                    3'b000: begin                 // ADD / SUB
                        alu_sel   = SEL_ADDER;
                        adder_sub = funct7b5;     // NOTE: main decoder must drive funct7b5=0 for ADDI
                    end

                    3'b001: begin                 // SLL / SLLI
                        alu_sel  = SEL_SHIFT;
                        shift_op = SH_SLL;
                    end

                    3'b010: begin                 // SLT / SLTI (signed)
                        alu_sel    = SEL_CMP;
                        cmp_signed = 1'b1;        // compare_unit is self-contained; adder not needed
                    end

                    3'b011: begin                 // SLTU / SLTIU (unsigned)
                        alu_sel    = SEL_CMP;
                        cmp_signed = 1'b0;
                    end

                    3'b100: begin                 // XOR / XORI
                        alu_sel  = SEL_LOGIC;
                        logic_cb = CB_XOR;
                    end

                    3'b101: begin                 // SRL / SRA (SRLI / SRAI)
                        alu_sel  = SEL_SHIFT;
                        shift_op = funct7b5 ? SH_SRA : SH_SRL;
                    end

                    3'b110: begin                 // OR / ORI
                        alu_sel  = SEL_LOGIC;
                        logic_cb = CB_OR;
                    end

                    3'b111: begin                 // AND / ANDI
                        alu_sel  = SEL_LOGIC;
                        logic_cb = CB_AND;
                    end

                    default: ;
                endcase
            end

            default: ;
        endcase
    end

endmodule

