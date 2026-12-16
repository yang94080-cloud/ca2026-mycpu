# T1 Q2 Results — A Smaller RAM

Both runs used the T1 single-cycle model with `RAM_BYTES=2097152` (2 MiB).
The valid RAM range was `0x80000000` through `0x801FFFFF`.
The simulator identified `7134093312` as the commit containing the
[prediction](t1-q2.md) in both runs.

## Original ELF

The original `quicksort.elf` halted with `BadAddress` at PC `0x80000194`,
as predicted. The simulator returned exit code `69`, which is `64 + 5`
for halt cause `5`.

```text
sim: halted: cause=5 (bad-address) pc=0x80000194 cycles=820 instret=819
```

The last two instruction records show the stack adjustment and the faulting
store. From `build/t1-q2.retire.log`:

```text
pc=80000190 inst=fe010113 next=80000194 rd=2 val=803fffe0 mem=- csr=- trap=- halt=0 mip=-
pc=80000194 inst=00912a23 next=80000194 rd=0 val=00000000 mem=- csr=- trap=- halt=5 mip=-
idle 1
end cycles=820 instret=819 halt=5
```

The original linker script used a 4 MiB RAM layout and placed `__stack_top`
at `0x80400000`. In `main`, `addi sp,sp,-32` changed `sp` to `0x803FFFE0`.
The next instruction, `sw s1,20(sp)`, targeted `0x803FFFE0 + 0x14 =
0x803FFFF4`. That address falls outside the model's RAM range. `DataBus`
returned an error for the unmapped address, `MemoryAccess` signaled a fault,
and the CPU halted with `BadAddress`. The store did not retire.

## ELF linked for 2 MiB

I changed the RAM length from `4M` to `2M` in a copy of the linker script
and used that copy to link a new ELF. The same T1 model ran both ELFs.
`nm` confirmed the new stack top:

```text
80200000 B __stack_top
```

The rebuilt program completed normally on the 2 MiB model:

```text
n=200 min=-8376441 max=8366059
sorted=1 checksum=0xbbb77bac
cycles=31237 instret=31237
```

The fixed run's retire log is `build/t1-q2-fixed/retire.log`.
Changing the linker layout placed the stack inside the RAM available to the
program and allowed `quicksort` to finish.