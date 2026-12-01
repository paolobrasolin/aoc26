// AoC 2026 day 1 part 2 as a complete aarch64 Linux executable, written out byte by byte.
// `as` assembles this file and `objcopy -O binary` dumps the bytes as they are: no linker, no libc.
// The resulting file is exactly: ELF header (64 B) + program header (56 B) + code.

        .equ  BASE, 0x400000                // the memory address the kernel loads the file at

// ---- ELF header: "this is a 64-bit arm64 Linux executable, start running at e_entry" ----
ehdr:   .byte 0x7f, 'E', 'L', 'F'           // magic number
        .byte 2                             // 64-bit
        .byte 1                             // little-endian
        .byte 1                             // ELF version 1
        .byte 0                             // OS ABI: System V (plain Linux)
        .zero 8                             // padding
        .hword 2                            // e_type: executable
        .hword 183                          // e_machine: AArch64
        .word 1                             // e_version
        .quad BASE + _start - ehdr          // e_entry: address of the first instruction
        .quad phdr - ehdr                   // e_phoff: where the program header table starts
        .quad 0                             // e_shoff: no section headers (only linkers and debuggers want them)
        .word 0                             // e_flags
        .hword 64                           // e_ehsize: size of this header
        .hword 56                           // e_phentsize: size of one program header
        .hword 1                            // e_phnum: one program header
        .hword 0, 0, 0                      // e_shentsize, e_shnum, e_shstrndx: no sections

// ---- program header: "map the whole file at BASE, plus 2 MiB of zeroed memory after it" ----
phdr:   .word 1                             // p_type: PT_LOAD, a piece of file to put in memory
        .word 7                             // p_flags: readable + writable + executable
        .quad 0                             // p_offset: starting at the beginning of the file
        .quad BASE                          // p_vaddr: ...placed at this address
        .quad BASE                          // p_paddr: (unused)
        .quad file_end - ehdr               // p_filesz: the whole file
        .quad file_end - ehdr + 0x200000    // p_memsz: more than the file; the kernel zero-fills the rest
        .quad 0x10000                       // p_align: 64 KiB, so it loads with 4, 16 or 64 KiB pages

// ---- the program. Registers are the variables: x0-x30 are 64-bit, w0-w30 their low 32 bits ----
_start:
        adr   x19, file_end                 // x19 = counts: 1000 x 4-byte counters, in the zeroed memory
        add   x20, x19, #4000               // x20 = input buffer, right after the counters
        mov   x21, x20                      // x21 = end of the input read so far

// read all of stdin. A syscall: number in x8, arguments in x0-x5, `svc #0`, result in x0
read:   mov   x0, #0                        // fd 0 = stdin
        mov   x1, x21                       // where to put the bytes
        mov   x2, #0x10000                  // at most 64 KiB per call
        mov   x8, #63                       // 63 = read
        svc   #0                            // x0 = bytes read: 0 at end of input, negative on error
        cmp   x0, #0
        b.le  parse                         // branch if less or equal: done reading
        add   x21, x21, x0
        b     read

// parse the decimal numbers and count each one
parse:  mov   w0, #10
        strb  w0, [x21], #1                 // append a newline (post-index: store, then x21 += 1)
        mov   x1, #0                        // x1 = number being parsed
        mov   x2, x20                       // x2 = cursor
        mov   x4, #10                       // x4 = 10, for the arithmetic (and as the newline character later)
char:   cmp   x2, x21
        b.eq  select                        // end of input
        ldrb  w3, [x2], #1                  // w3 = *cursor, then cursor += 1
        sub   w3, w3, #'0'                  // w3 = digit value, if it was a digit
        cmp   w3, #9
        b.hi  sep                           // unsigned > 9: not a digit (bytes below '0' wrap around to huge)
        madd  x1, x1, x4, x3                // x1 = x1 * 10 + digit
        b     char
sep:    cbz   x1, char                      // no number pending
        ldr   w5, [x19, x1, lsl #2]         // counts[x1] += 1  (lsl #2: index x 4 bytes per counter)
        add   w5, w5, #1
        str   w5, [x19, x1, lsl #2]
        mov   x1, #0
        b     char

// three times: find the least common ID that appears at all, multiply it in, mark it as unused
select: mov   x5, #1                        // x5 = product
        mov   x6, #3                        // x6 = picks left
pick:   mov   x7, #0                        // x7 = best ID so far
        mov   w9, #-1                       // w9 = its count - 1; start at the largest possible value
        mov   x8, #0                        // x8 = ID being looked at
scan:   ldr   w10, [x19, x8, lsl #2]        // w10 = counts[x8]
        sub   w10, w10, #1                  // count - 1: an unused ID (0) wraps around to 0xFFFFFFFF, never picked
        cmp   w10, w9
        b.hs  next                          // branch if higher or same: not less common
        mov   w9, w10
        mov   x7, x8
next:   add   x8, x8, #1
        cmp   x8, #1000
        b.ne  scan
        str   wzr, [x19, x7, lsl #2]        // counts[best] = 0, i.e. unused from now on
        mul   x5, x5, x7
        subs  x6, x6, #1                    // subs also sets the flags, for the b.ne below
        b.ne  pick

// print x5 in decimal: peel off digits right to left into a scratch area, then write it out
        add   x1, x20, #32                  // x1 = end of the scratch area (the input buffer is free now)
        strb  w4, [x1]                      // a newline at the end (w4 is still 10)
        mov   x3, x1                        // x3 = start of the text, moving left
digit:  udiv  x6, x5, x4                    // x6 = x5 / 10
        msub  x7, x6, x4, x5                // x7 = x5 - x6 * 10, the last digit
        add   w7, w7, #'0'
        strb  w7, [x3, #-1]!                // pre-index: x3 -= 1, then store there
        mov   x5, x6
        cbnz  x5, digit
        mov   x0, #1                        // fd 1 = stdout
        add   x2, x1, #1                    // length = (end + 1) - start
        sub   x2, x2, x3
        mov   x1, x3
        mov   x8, #64                       // 64 = write
        svc   #0
        mov   x0, #0                        // exit status 0
        mov   x8, #93                       // 93 = exit
        svc   #0

file_end:                                   // the file ends here; memory goes on (p_memsz), all zeros
