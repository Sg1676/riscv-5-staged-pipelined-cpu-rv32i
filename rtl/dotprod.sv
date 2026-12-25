`timescale 1ns / 1ps
// dotprod: Custom DOTPROD: sum of four signed 8x8-bit products (four mult8x8 lanes).


module dotprod (
    input  logic signed  [7:0] a [4],   // four multiplicand lanes
    input  logic signed  [7:0] b [4],   // four multiplier lanes
    output logic signed [31:0] result   // sum of the four products
);
    // each lane's 16-bit signed product
    logic [15:0] prod [4];

    // four 8x8 multiplier lanes
    genvar k;
    generate
        for (k = 0; k < 4; k++) begin : gen_lane
            mult8x8 u_mult (
                .M       (a[k]),
                .B       (b[k]),
                .product (prod[k])
            );
        end
    endgenerate

    // sum the four signed products into 32 bits
    assign result = $signed(prod[0]) + $signed(prod[1])
                  + $signed(prod[2]) + $signed(prod[3]);
endmodule