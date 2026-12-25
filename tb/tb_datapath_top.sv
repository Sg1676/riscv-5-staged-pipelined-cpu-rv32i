`timescale 1ns / 1ps
// tb_datapath_top: Top-level testbench: runs sw/program.hex and checks the register file.




module tb_datapath_top;

    logic clk;
    logic rst;

    // instantiate the CPU
    datapath_top dut(.clk(clk), .rst(rst));

    // ---- clock: 10ns period ----
    initial clk = 0;
    always #5 clk = ~clk;

    // ---- reset, then run ----
    initial begin
        rst = 1;
        @(posedge clk);          // hold reset one edge
        @(posedge clk);
        rst = 0;                 // release reset

        // run enough cycles for the program (1 instr/cycle in single-cycle)
        repeat (100) @(posedge clk);

        // ---- dump registers ----
        $display("---- Register file ----");
        for (int i = 0; i < 29; i++)
            $display("x%0d = %0d (0x%08h)", i,
                     dut.l5.regarray[i], dut.l5.regarray[i]);

        // ---- dump first few data-memory words ----
        $display("---- Data memory ----");
        for (int i = 0; i < 4; i++)
            $display("mem[%0d] = %0d (0x%08h)", i,
                     dut.l8.dmem[i], dut.l8.dmem[i]);

        // ---- example self-checks (fill in expected values from your trace) ----
check_reg(1, 5);
check_reg(2, 8);
check_reg(3, 13);
check_reg(4, 5);
check_reg(5, 5);
check_reg(6, 13);
check_reg(7, 0);
check_reg(8, 20);
check_reg(9, 6);
check_reg(10, 1);
check_reg(11, 0);
check_reg(12, -8);
check_reg(13, -1);
check_reg(14, 1);
check_reg(15, 1);
check_reg(16, 8192);
check_reg(17, 64);
check_reg(19, 13);
check_reg(20, 18);
check_reg(21, 13);
check_reg(22, 50);
check_reg(25, 7);
check_reg(26, 10);
check_reg(28, 222);
check_reg(29, 136);
check_reg(31, 123);

        // ... add x2, x4, x5, x6, and a memory check yourself

        $finish;
    end

    // ---- self-check task ----
    task check_reg(input int idx, input int expected);
        if (dut.l5.regarray[idx] === expected)
            $display("PASS: x%0d == %0d", idx, expected);
        else
            $display("FAIL: x%0d == %0d, expected %0d",
                     idx, dut.l5.regarray[idx], expected);
    endtask

endmodule