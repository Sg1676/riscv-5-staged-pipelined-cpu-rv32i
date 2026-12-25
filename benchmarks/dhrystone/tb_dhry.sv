`timescale 1ns/1ps
module tb_dhry;
    logic clk = 0, rst = 1;
    always #5 clk = ~clk;
    datapath_top dut(.clk(clk), .rst(rst));
    longint cycles = 0, t_start = -1, t_stop = -1;
    int unsigned halt_pc;
    localparam logic [31:0] MARKER = 32'h001FFF00;
    always @(posedge clk) if (!rst) begin
        cycles++;
        if (dut.memwrite_mem && dut.alu_result_mem == MARKER) begin
            if (dut.rs2_data_mem == 1) t_start = cycles; else t_stop = cycles;
        end
    end
    initial begin
        if (!$value$plusargs("halt=%h", halt_pc)) $fatal(1, "need +halt=");
        repeat (3) @(posedge clk); rst = 0;
        while (dut.pc != halt_pc && cycles < 50_000_000) @(posedge clk);
        repeat (20) @(posedge clk);
        begin int fd; int unsigned a, b0, e0;
            if ($value$plusargs("db=%h", b0) && $value$plusargs("de=%h", e0)) begin
                fd = $fopen("data_dump.txt", "w");
                for (a = b0; a < e0; a += 4) $fdisplay(fd, "%08x %08x", a, dut.l8.dmem[a[20:2]]);
                $fclose(fd);
            end
        end
        $display("CYCLES_TOTAL %0d", cycles);
        $display("CYCLES_MEASURED %0d", t_stop - t_start);
        $finish;
    end
endmodule
