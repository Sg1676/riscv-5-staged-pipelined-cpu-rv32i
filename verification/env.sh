# Common settings for the verification scripts (source this file).
# Every tool is looked up on PATH; override any variable in your environment.
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
: "${RISCV_PREFIX:=riscv-none-elf-}"   # GCC >= 15 (required by ACT4), e.g. xPack riscv-none-elf-gcc 15.2
: "${SAIL:=sail_riscv_sim}"            # Sail RISC-V reference model 0.16
: "${BUILD:=$ROOT/build}"              # all generated files go here (git-ignored)
RTL=$ROOT/rtl
# the core without its memories (each testbench supplies 2 MiB harness memories instead)
RTL_SRCS=$(ls "$RTL"/*.sv | grep -v -E '/(im|dm)\.sv$' | tr '\n' ' ')
HARNESS=$ROOT/verification/act4/harness
SAIL_CFG=$ROOT/verification/act4/config/sail.json
VFLAGS="-Wno-fatal -Wno-lint -Wno-style -Wno-UNOPTFLAT"
mkdir -p "$BUILD"

# ELF -> one little-endian 32-bit word per line, for $readmemh
elf2hex() {  # <elf> <out.hex>
  "${RISCV_PREFIX}objcopy" -O binary "$1" "$2.bin"
  python3 -I -c "
import sys, struct
b = open(sys.argv[1], 'rb').read(); b += b'\0' * ((4 - len(b) % 4) % 4)
open(sys.argv[2], 'w').write('\n'.join('%08x' % w for w in struct.unpack('<%dI' % (len(b) // 4), b)) + '\n')" "$2.bin" "$2"
  rm -f "$2.bin"
}
sym() { "${RISCV_PREFIX}nm" "$1" | awk -v n="$2" '$3==n {print $1}'; }   # <elf> <symbol>
