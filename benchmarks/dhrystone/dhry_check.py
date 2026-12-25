"""Check Dhrystone final values from the testbench memory dump.
usage: python3 -I dhry_check.py <nm_output> <data_dump.txt> <number_of_runs>
"""
import sys

nm = {}
for line in open(sys.argv[1]):
    p = line.split()
    if len(p) == 3:
        nm[p[2]] = int(p[0], 16)
mem = {}
for line in open(sys.argv[2]):
    a, v = line.split()
    mem[int(a, 16)] = int(v, 16)
runs = int(sys.argv[3])

def w(addr):
    return mem[addr & ~3]
def byte(addr):
    return (w(addr) >> (8 * (addr & 3))) & 0xFF
def s32(x):
    return x - (1 << 32) if x & 0x80000000 else x
def cstr(addr, n=31):
    out = bytearray()
    for i in range(n):
        c = byte(addr + i)
        if c == 0:
            break
        out.append(c)
    return out.decode('latin1')

ok = True
def check(name, got, exp):
    global ok
    good = got == exp
    ok &= good
    print(f"  {name:<28} = {got!r:<36} expected {exp!r:<36} {'OK' if good else 'MISMATCH'}")

check("Int_Glob", s32(w(nm["Int_Glob"])), 5)
check("Bool_Glob", s32(w(nm["Bool_Glob"])), 1)
check("Ch_1_Glob", chr(byte(nm["Ch_1_Glob"])), 'A')
check("Ch_2_Glob", chr(byte(nm["Ch_2_Glob"])), 'B')
check("Arr_1_Glob[8]", s32(w(nm["Arr_1_Glob"] + 8 * 4)), 7)
check("Arr_2_Glob[8][7]", s32(w(nm["Arr_2_Glob"] + (8 * 50 + 7) * 4)), runs + 10)

# struct record { Ptr_Comp; Discr; union { struct { Enum_Comp; Int_Comp; char Str_Comp[31]; } } }
P = w(nm["Ptr_Glob"]); N = w(nm["Next_Ptr_Glob"])
check("Ptr_Glob->Ptr_Comp == Next_Ptr_Glob->Ptr_Comp", w(P) == w(N), True)
check("Ptr_Glob->Discr", s32(w(P + 4)), 0)
check("Ptr_Glob->Enum_Comp", s32(w(P + 8)), 2)
check("Ptr_Glob->Int_Comp", s32(w(P + 12)), 17)
check("Ptr_Glob->Str_Comp", cstr(P + 16), "DHRYSTONE PROGRAM, SOME STRING")
check("Next_Ptr_Glob->Discr", s32(w(N + 4)), 0)
check("Next_Ptr_Glob->Enum_Comp", s32(w(N + 8)), 1)
check("Next_Ptr_Glob->Int_Comp", s32(w(N + 12)), 18)
check("Next_Ptr_Glob->Str_Comp", cstr(N + 16), "DHRYSTONE PROGRAM, SOME STRING")
print("DHRYSTONE_RESULTS", "ALL_CORRECT" if ok else "WRONG")
