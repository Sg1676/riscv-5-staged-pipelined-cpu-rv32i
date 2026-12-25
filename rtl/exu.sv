`timescale 1ns / 1ps
// exu: Execution unit: adder, logic, shifter, comparator and DOTPROD in parallel, one result selected.


// =============================================================================
// exu_top.sv
// Execution unit top level.
//
// Instantiates every functional unit in parallel (they all compute each cycle),
// then selects exactly one result via the decoder's select signals. This is how
// a real ALU works: parallel evaluation, selective output.
//
// Port-name assumptions (verify against your actual module headers):
//   adder_unit       : a,b,sub,cin,sum,cout,overflow,N,Z,C,V
//   logic_unit       : a,b,funct3,result
//   funnel_shifter   : a,shamt,mode,result
//   compare_unit     : a,b,N,V,C,Z,is_signed,less_than,equal
//   dot_product_unit : a,b,result
// =============================================================================
module exu (
    input  logic [31:0] a,
    input  logic [31:0] b,
    input  logic [1:0]  alu_op,
    input  logic [2:0]  funct3,
    input  logic        funct7b5,

    output logic [31:0] result,
    output logic [3:0]  flags,   // {N, Z, C, V}
    output logic        zero
);

    // ---- control signals from the decoder -----------------------------------
    logic [1:0] alu_sel;
    logic       use_dotprod;
    logic       adder_sub;
    logic [2:0] shift_op;
    logic [2:0] logic_cb;
    logic       cmp_signed;

    alu_control u_ctrl (
        .alu_op      (alu_op),
        .funct3      (funct3),
        .funct7b5    (funct7b5),
        .alu_sel     (alu_sel),
        .use_dotprod (use_dotprod),
        .adder_sub   (adder_sub),
        .shift_op    (shift_op),
        .logic_cb    (logic_cb),
        .cmp_signed  (cmp_signed)
    );

    // ---- adder : result + NZCV flags ----------------------------------------
    logic [31:0] adder_result;
    logic        n_flag, z_flag, c_flag, v_flag;

    adder_unit u_adder (
        .a      (a),
        .b      (b),
        .sub    (adder_sub),
        .result (adder_result),
        .N      (n_flag),
        .Z      (z_flag),
        .C      (c_flag),
        .V      (v_flag)
    );

    // ---- logic --------------------------------------------------------------
    logic [31:0] logic_result;
    logic_unit u_logic (
        .a  (a),
        .b  (b),
        .cb (logic_cb),
        .y  (logic_result)
    );

    // ---- shifter : shift amount = low 5 bits of B ---------------------------
    logic [31:0] shift_result;
    shifter_unit u_shift (
        .a     (a),
        .shamt (b[4:0]),
        .op    (shift_op),
        .y     (shift_result)
    );

    // ---- compare : self-contained, 1-bit less-than result -------------------
    logic less_than;
    compare_unit u_cmp (
        .a  (a),
        .b  (b),
        .op (cmp_signed),
        .y  (less_than)
    );

    // ---- DOTPROD : split the two 32-bit operands into four signed bytes -----
    logic signed [7:0]  dot_a [4];
    logic signed [7:0]  dot_b [4];
    logic        [31:0] dot_result;

    assign dot_a[0] = a[7:0];
    assign dot_a[1] = a[15:8];
    assign dot_a[2] = a[23:16];
    assign dot_a[3] = a[31:24];
    assign dot_b[0] = b[7:0];
    assign dot_b[1] = b[15:8];
    assign dot_b[2] = b[23:16];
    assign dot_b[3] = b[31:24];

    dotprod u_dot (
        .a      (dot_a),
        .b      (dot_b),
        .result (dot_result)
    );

    // ---- result MUX ---------------------------------------------------------
    logic [31:0] alu_result;
    always_comb begin
        unique case (alu_sel)
            2'b00:   alu_result = adder_result;
            2'b01:   alu_result = logic_result;
            2'b10:   alu_result = shift_result;
            2'b11:   alu_result = {31'b0, less_than};  // SLT / SLTU
            default: alu_result = adder_result;
        endcase
    end

    // DOTPROD overrides the 4-way MUX (it is the 5th source)
    assign result = use_dotprod ? dot_result : alu_result;

    // ---- flag / zero outputs ------------------------------------------------
    assign flags = {n_flag, z_flag, c_flag, v_flag};
    assign zero  = z_flag;

endmodule

