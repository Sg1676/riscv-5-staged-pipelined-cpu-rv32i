`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 19.06.2026 16:44:36
// Design Name: 
// Module Name: pp_array
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
/////
module pp_array (
    input  logic signed [7:0] M,        // multiplicand
    input  logic        [7:0] B,        // multiplier
    output logic       [15:0] rows [4]  // four Booth partial-product rows
);
    // append a 0 at the LSB end so the b[-1]=0 look-back falls out for k=0
    logic [8:0] Bext;
    assign Bext = {B, 1'b0};

    genvar k;
    generate
        for (k = 0; k < 4; k++) begin : gen_pp
            // window for group k = { B[2k+1], B[2k], B[2k-1] } = Bext[2k+2 : 2k]
            logic [2:0] win;
            assign win = Bext[2*k +: 3];

            logic neg, two, one;
            booth_enc u_enc (.win(win), .neg(neg), .two(two), .one(one));

            logic [9:0] mult;
            pp_gen u_pp (.M(M), .neg(neg), .two(two), .one(one), .out(mult));

            // sign-extend 9 -> 16, then shift left by i = 2k
            logic [15:0] ext;
            assign ext = {{6{mult[9]}}, mult};
            assign rows[k] = ext << (2*k);
        end
    endgenerate
endmodule