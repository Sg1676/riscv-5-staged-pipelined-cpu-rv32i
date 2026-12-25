// Verilator main for tb_trace: same loop as Verilator's generated --main, plus saving line
// coverage to ./coverage.dat at the end (Verilator 5.020's generated main does not save it).
#include "verilated.h"
#include "verilated_cov.h"
#include "Vtb_trace.h"

int main(int argc, char** argv, char**) {
    Verilated::debug(0);
    const std::unique_ptr<VerilatedContext> contextp{new VerilatedContext};
    contextp->commandArgs(argc, argv);
    const std::unique_ptr<Vtb_trace> topp{new Vtb_trace{contextp.get()}};
    while (!contextp->gotFinish()) {
        topp->eval();
        if (!topp->eventsPending()) break;
        contextp->time(topp->nextTimeSlot());
    }
    topp->final();
    contextp->coveragep()->write("coverage.dat");
    return 0;
}
