# riscv-tests

The official self-checking test programs for RISC-V CPUs. `make test-riscv` runs them on `code/soc.v`.

| Folder | What | Tests |
|---|---|---|
| `isa/rv32ui` | base instructions | 43 |
| `isa/rv32um` | multiply and divide | 8 |
| `isa/rv32mi` | machine mode: CSRs, traps, misaligned accesses | 16 |
| `own` | written for this project: loads and stores in program memory, `fence.i` | 4 |

`isa/` and `env/` are unchanged copies from <https://github.com/riscv-software-src/riscv-tests>
(commit `d11abcf`, `env` at `6de71ed`), only the files that these 67 programs need. Their licenses are
`LICENSE` and `env/LICENSE`. The `rv64..` folders are there because many 32-bit tests include the
64-bit file.

Made for this chip: `link.ld` (code at 0, data at `0x0001_0000`) and `link_code.ld`. The second one
puts the data of `fence_i` into program memory, because that test runs code from its own data.

`pmpaddr` and `breakpoint` pass because the CPU says correctly that it has no memory protection and no
debug triggers. This is not the bigger set of architecture tests, which compares with a reference model.
