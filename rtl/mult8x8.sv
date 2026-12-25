`timescale 1ns / 1ps
// mult8x8: 8x8-bit signed multiplier (radix-4 Booth encoding + partial-product summation).


module mult8x8 (
    input  logic signed [7:0] M,        // multiplicand
    input  logic signed [7:0] B,        // multiplier
    output logic       [15:0] product   // 16-bit signed product
);
    // the cable carrying the four Booth rows from the array into the reducer
    logic [15:0] rows [4];

    // one instance: builds all four partial-product rows
    pp_array u_array (
        .M    (M),
        .B    (B),
        .rows (rows)
    );

    // one instance: sums the four rows into the product
    wallace_red u_wallace (
        .rows    (rows),
        .product (product)
    );
endmodule
