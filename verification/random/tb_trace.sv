`timescale 1ns/1ps
// Lock-step trace testbench for datapath_top (Phase 1 verification).
// Logs every architectural effect in program order, in the same form the compare script extracts
// from the Sail reference trace:
//   R <pc> x<rd> <value>              register write (WB stage, rd != x0)
//   W <pc> <addr> <bytes> <data>      store (MEM stage), data masked to the access size
// Ends at the first store to +tohost=<hex> (PASS if value 1), or TIMEOUT after +maxcycles.
// No RTL change: only observes existing pipeline-register signals.
module tb_trace;
    logic clk = 0, rst = 1;
    always #5 clk = ~clk;
    datapath_top dut(.clk(clk), .rst(rst));

    int unsigned tohost, maxcycles, cycles;
    int fd;
    string tracefile;
    logic done = 0;
    logic [31:0] final_value;

    initial begin
        if (!$value$plusargs("tohost=%h", tohost)) $fatal(1, "need +tohost=<hex>");
        if (!$value$plusargs("maxcycles=%d", maxcycles)) maxcycles = 5_000_000;
        if (!$value$plusargs("trace=%s", tracefile)) tracefile = "core.trace";
        fd = $fopen(tracefile, "w");
        repeat (3) @(posedge clk);
        rst = 0;
        cycles = 0;
        while (!done && cycles < maxcycles) begin
            @(posedge clk);
            cycles++;
        end
        $fclose(fd);
        if (!done)                 $display("RESULT TIMEOUT cycles=%0d", cycles);
        else if (final_value == 1) $display("RESULT PASS cycles=%0d", cycles);
        else                       $display("RESULT FAIL cycles=%0d tohost=%08x", cycles, final_value);
        $finish;
    end

    // Sample just before the rising edge: WB (older instruction) first, then MEM, so the log is in program order.
    logic [31:0] st_data;
    int          st_bytes;
    always @(negedge clk) if (!rst) begin
        // When the tohost store is in MEM, the only older instruction still in flight is in WB (logged
        // just below, before `done` is set), so nothing older is lost by stopping the log there.
        if (!done && dut.regwrite_wb && dut.rd_addr_wb != 0)
            $fdisplay(fd, "R %08x x%0d %08x", dut.pc_plus4_wb - 32'd4, dut.rd_addr_wb, dut.write_data);
        if (!done && dut.memwrite_mem) begin
            case (dut.funct3_mem[1:0])
                2'b00:   begin st_bytes = 1; st_data = dut.rs2_data_mem & 32'hFF;   end
                2'b01:   begin st_bytes = 2; st_data = dut.rs2_data_mem & 32'hFFFF; end
                default: begin st_bytes = 4; st_data = dut.rs2_data_mem;            end
            endcase
            $fdisplay(fd, "W %08x %08x %0d %08x", dut.pc_plus4_mem - 32'd4, dut.alu_result_mem, st_bytes, st_data);
            if (dut.alu_result_mem == tohost) begin
                final_value = dut.rs2_data_mem;
                done = 1;
            end
        end
    end
endmodule
