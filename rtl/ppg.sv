`timescale 1ns / 1ps
// ppg: Radix-4 Booth encoder (booth_enc).


module booth_enc (
    input  logic [2:0] win,   
    output logic       neg,   
    output logic       two,   
    output logic       one    
);
    assign neg = win[2];
    assign one = win[1] ^ win[0];
    assign two = (win[2] & ~win[1] & ~win[0]) | (~win[2] & win[1] & win[0]);
endmodule
