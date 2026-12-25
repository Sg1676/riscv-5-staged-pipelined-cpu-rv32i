`timescale 1ns/1ps
// ACT4 testbench for datapath_top (derived from harness/tb_compliance.sv).
// End of test = the core's first store to `tohost` (address from +tohost=<hex>).
//   value 1 -> PASS, anything else -> FAIL, no store within +maxcycles -> TIMEOUT (= FAIL).
module tb_act4;
    logic clk = 0, rst = 1;
    always #5 clk = ~clk;
    datapath_top dut(.clk(clk), .rst(rst));

    int unsigned tohost, maxcycles, cycles;
    logic        done = 0;
    logic [31:0] value;
    logic [31:0] store_pc_hint;

    initial begin
        if (!$value$plusargs("tohost=%h", tohost)) $fatal(1, "need +tohost=<hex>");
        if (!$value$plusargs("maxcycles=%d", maxcycles)) maxcycles = 2_000_000;
        repeat (3) @(posedge clk);
        rst = 0;
        cycles = 0;
        while (!done && cycles < maxcycles) begin
            @(posedge clk);
            cycles++;
        end
        if (!done)            $display("RESULT TIMEOUT cycles=%0d", cycles);
        else if (value == 1)  $display("RESULT PASS cycles=%0d tohost=%08x", cycles, value);
        else                  $display("RESULT FAIL cycles=%0d tohost=%08x", cycles, value);
        $finish;
    end

    // A store in the MEM stage whose address is tohost (word store of the low word).
    always @(negedge clk) if (!rst && !done) begin
        if (dut.memwrite_mem && dut.alu_result_mem == tohost) begin
            value = dut.rs2_data_mem;
            done  = 1;
        end
    end
endmodule
