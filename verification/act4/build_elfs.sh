#!/bin/bash
# Generate the ACT4 self-checking ELFs for this core.
# Needs a riscv-arch-test checkout (ACT4 framework set up as its README describes) in $ACT4_DIR.
# Results in this repo were produced with riscv-arch-test commit 2e98000625044721ad1b0a586b64d92cdf88f0ee.
set -eu
source "$(dirname "$0")/../env.sh"
: "${ACT4_DIR:?set ACT4_DIR to your riscv-arch-test checkout}"
rm -rf "$ACT4_DIR/config/rv32i-5stage"
cp -r "$ROOT/verification/act4/config" "$ACT4_DIR/config/rv32i-5stage"
cd "$ACT4_DIR"
CONFIG_FILES=config/rv32i-5stage/test_config.yaml make
echo "ELFs: $(find work/rv32i-5stage/elfs -name '*.elf' | wc -l) in $ACT4_DIR/work/rv32i-5stage/elfs"
