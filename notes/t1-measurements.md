# T1 question measurements

Student: P76144477.
Commands run from the `ca2026-mycpu/` repository root.

## Q1 — UART console

All runs used 4 MiB RAM, produced the same 232 output bytes, and exited
with 0. Both UART measurements match their predictions.

| Console | Divider | Cycles | Instret | Idle cycles | Failed STATUS polls |
|---|---:|---:|---:|---:|---:|
| SimCtrl | 16 | 33,624 | 33,624 | 0 | — |
| UART | 8 | 41,658 | 41,658 | 0 | 750 |
| UART | 32 | 88,145 | 88,145 | 0 | 7,391 |

`uart_putc` polls STATUS until TX_READY, then writes TXDATA. Its calls,
flag handling, loads, tests, and branches account for the 8,034 extra
instructions at divider 8. Each failed poll adds seven instructions, so
6,641 additional retries explain the divider-32 increase:

```text
88145 - 41658 = (7391 - 750) * 7 = 46487
```

The traces contain 982 and 7,623 STATUS reads respectively, including
232 successful polls each. After the sole producer sees a free FIFO slot,
that slot remains available for its store. Both runs retire one instruction
per cycle, with no hardware wait cycles.

Without STATUS polling, fewer instructions would retire, but stores to
a full FIFO would wait for space. Those wait cycles would increase cycles
without increasing instret. The total cycle count would depend on how much
UART transmission occurs while the CPU executes other instructions.

Exercise 1.5 supplies the word store's four byte strobes; 1.6 waits for
`resp.valid`; 1.7 forwards the UART response; and 1.1 holds the PC until
commit. Together, these keep the store pending until the UART accepts it.

Build and run commands:

```sh
mkdir -p build/t1-report
make -C 1-single-cycle verilator UART_DIVIDER=16 RAM_BYTES=4194304 'SBT=sbt --no-server'
make -C 1-single-cycle sim UART_DIVIDER=16 RAM_BYTES=4194304 'SBT=sbt --no-server' ELF=../build/sw/mycpu/rv32i/strings.elf
make -C software strings CONSOLE_UART=1 BUILD=../build/uart
make -C 1-single-cycle verilator UART_DIVIDER=8 RAM_BYTES=4194304 'SBT=sbt --no-server'
make -C 1-single-cycle sim UART_DIVIDER=8 RAM_BYTES=4194304 'SBT=sbt --no-server' ELF=../build/uart/sw/mycpu/rv32i/strings.elf 'SIM_ARGS=+retire-log=../build/t1-report/q1-8.retire.log +uart-log=../build/t1-report/q1-8.uart.log'
make -C 1-single-cycle verilator UART_DIVIDER=32 RAM_BYTES=4194304 'SBT=sbt --no-server'
make -C 1-single-cycle sim UART_DIVIDER=32 RAM_BYTES=4194304 'SBT=sbt --no-server' ELF=../build/uart/sw/mycpu/rv32i/strings.elf 'SIM_ARGS=+retire-log=../build/t1-report/q1-32.retire.log +uart-log=../build/t1-report/q1-32.uart.log'
```

## Q2 — 2 MiB RAM

The model used RAM_BYTES=2097152 and UART divider 16. The original
quicksort ELF halted as predicted: `sw s1,20(sp)` at PC `0x80000194`
accessed `0x803ffff4`, producing cause 5 and harness exit 69.

The 4 MiB linker layout puts `__stack_top` at `0x80400000`. After the
32-byte stack allocation, `sp + 20 = 0x803ffff4`, beyond the hardware's
upper bound of `0x80200000`. DataBus reports the unmapped address,
MemoryAccess raises a fault, and CPU selects BadAddress:

```text
pc=80000190 inst=fe010113 next=80000194 rd=2 val=803fffe0 mem=- csr=- trap=- halt=0 mip=-
pc=80000194 inst=00912a23 next=80000194 rd=0 val=00000000 mem=- csr=- trap=- halt=5 mip=-
idle 1
end cycles=820 instret=819 halt=5
```

The harness printed:

```text
sim: halted: cause=5 (bad-address) pc=0x80000194 cycles=820 instret=819
```

Its exit code was `64 + 5 = 69`; the enclosing make command returned 2.
Relinking with `LENGTH = 2M` moved `__stack_top` to `0x80200000` and made
quicksort run successfully on the same model.

| ELF layout | Result | Cycles | Instret | Harness exit |
|---|---|---:|---:|---:|
| Original 4 MiB | BadAddress | 820 | 819 | 69 |
| Relinked 2 MiB | `sorted=1 checksum=0xbbb77bac` | 31,237 | 31,237 | 0 |

The linker-script copy changes one value:

```python
from pathlib import Path
source = Path("software/runtime/link.ld").read_text()
target = Path("build/t1-report/link-2m.ld")
target.parent.mkdir(parents=True, exist_ok=True)
target.write_text(source.replace("LENGTH = 4M", "LENGTH = 2M"))
```

Build and run commands:

```sh
make -C 1-single-cycle verilator UART_DIVIDER=16 RAM_BYTES=2097152 'SBT=sbt --no-server'
make -C 1-single-cycle sim UART_DIVIDER=16 RAM_BYTES=2097152 'SBT=sbt --no-server' ELF=../build/sw/mycpu/rv32i/quicksort.elf SIM_ARGS=+retire-log=../build/t1-report/q2.retire.log
make -C software quicksort BUILD=../build/q2-ram2m 'LDFLAGS=-march=rv32i -mabi=ilp32 -nostdlib -static -T ../build/t1-report/link-2m.ld -Wl,--no-warn-rwx-segments'
make -C 1-single-cycle sim UART_DIVIDER=16 RAM_BYTES=2097152 'SBT=sbt --no-server' ELF=../build/q2-ram2m/sw/mycpu/rv32i/quicksort.elf SIM_ARGS=+retire-log=../build/t1-report/q2-relinked.retire.log
```

Successful program output:

```text
n=200 min=-8376441 max=8366059
sorted=1 checksum=0xbbb77bac
cycles=31237 instret=31237
```

## Q3 — Dhrystone loop counts

Both runs used 4 MiB RAM, UART divider 16, and the SimCtrl console. Both
printed `check: PASS`, and their region counts match the predictions.

| LOOPS | perf cycles | perf instret | perf cycles/loop | Whole-run cycles and instret |
|---|---:|---:|---:|---:|
| 1900 | 929,183 | 929,182 | 489 | 961,971 |
| 700 | 342,383 | 342,382 | 489 | 374,667 |

The two measurements give:

```text
cycles per loop = (929183 - 342383) / (1900 - 700) = 489
fixed overhead  = 342383 - 700 * 489 = 83 cycles
```

The integer `perf: cycles/loop` discards the fractional contribution of
the fixed overhead. In the 700-loop trace, all four counter loads execute
at PC `0x80000044`. Record numbers count instruction records from one.

| Read | MMIO address | Record | Returned value |
|---|---|---:|---:|
| Starting CYCLE | `0x10001008` | 11,052 | 11,051 |
| Starting INSTRET | `0x10001010` | 11,092 | 11,091 |
| Ending CYCLE | `0x10001008` | 353,435 | 353,434 |
| Ending INSTRET | `0x10001010` | 353,474 | 353,473 |

The starting reads are 40 instructions apart; the ending reads are 39
apart. Thus the instruction window is one instruction shorter:
`342383 + 39 - 40 = 342382`. Whole-program cycles and instret remain equal.

Build and run commands:

```sh
make -C 1-single-cycle verilator UART_DIVIDER=16 RAM_BYTES=4194304 'SBT=sbt --no-server'
make -C software dhrystone LOOPS=1900 BUILD=../build/loops1900
make -C 1-single-cycle sim UART_DIVIDER=16 RAM_BYTES=4194304 'SBT=sbt --no-server' ELF=../build/loops1900/sw/mycpu/rv32i/dhrystone.elf
make -C software dhrystone LOOPS=700 BUILD=../build/loops700
make -C 1-single-cycle sim UART_DIVIDER=16 RAM_BYTES=4194304 'SBT=sbt --no-server' ELF=../build/loops700/sw/mycpu/rv32i/dhrystone.elf SIM_ARGS=+retire-log=../build/t1-report/q3-700.retire.log
```

Counter-load excerpts from the 700-loop retire log:

```text
pc=80000044 inst=00052503 next=80000048 rd=10 val=00002b2b mem=r:10001008:4:00002b2b csr=- trap=- halt=0 mip=-
pc=80000044 inst=00052503 next=80000048 rd=10 val=00002b53 mem=r:10001010:4:00002b53 csr=- trap=- halt=0 mip=-
pc=80000044 inst=00052503 next=80000048 rd=10 val=0005649a mem=r:10001008:4:0005649a csr=- trap=- halt=0 mip=-
pc=80000044 inst=00052503 next=80000048 rd=10 val=000564c1 mem=r:10001010:4:000564c1 csr=- trap=- halt=0 mip=-
```

## Prediction history and evidence

The table below records when predictions were pushed and measurements
were run. The divider-32 prediction was added after the divider-8 run.

| Event | Commit |
|---|---|
| [Initial predictions](https://github.com/illdoCc/ca2026-mycpu/tree/9c2825bd0a04e3b29fcf95058cf759e40633996d/notes) | `9c2825b` |
| First assigned measurements | `9c2825b` |
| [Divider-32 prediction](https://github.com/illdoCc/ca2026-mycpu/blob/946ee54148f390fa1f96ba6e4d393e4ff613106d/notes/t1-q1.md) | `946ee54` |
| Divider-32 measurement | `946ee54` |
