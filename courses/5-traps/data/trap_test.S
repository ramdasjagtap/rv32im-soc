# private check of the reference trap design. Writes (tag, value) results to 0x1000_0010.
    .text
    .globl _start
_start:
    li   sp, 0x14000
    li   s11, 0x10000010        # result port
    la   t0, handler
    csrw mtvec, t0

    # 1: illegal instruction (all zeros)
    .word 0x00000000
    # 2: ecall
    ecall
    # 3: ebreak
    ebreak
    # 4: csr read/modify/write on mscratch
    li   t0, 0x0f0
    csrw mscratch, t0
    li   t1, 0x00f
    csrrs t2, mscratch, t1      # t2 = 0xf0, mscratch = 0xff
    csrrci t3, mscratch, 3      # t3 = 0xff, mscratch = 0xfc
    csrr t4, mscratch
    sw   t2, 0(s11)
    sw   t3, 0(s11)
    sw   t4, 0(s11)
    # 5: read-only CSR write -> illegal
    csrw cycle, zero
    # 6: forwarding into a CSR write
    li   t0, 5
    addi t0, t0, 1
    csrw mscratch, t0
    csrr t1, mscratch
    addi t1, t1, 100            # use straight after csrr (forwarding out of a CSR read)
    sw   t1, 0(s11)
    # 7: timer interrupt
    li   s0, 0                  # interrupt counter (handler increments s0)
    li   t0, 0x10002000
    lw   t1, 0(t0)              # mtime low
    addi t1, t1, 200
    sw   zero, 0xC(t0)          # mtimecmp high = 0
    sw   t1, 8(t0)              # mtimecmp low = now + 200
    li   t1, 0x80
    csrs mie, t1                # MTIE
    csrsi mstatus, 8            # MIE
    li   s1, 0
1:  addi s1, s1, 1              # busy main loop with loads, branches, a divide
    lw   t2, 0(sp)
    add  t3, t2, s1
    li   t4, 7
    div  t5, s1, t4
    beqz s0, 1b
    csrci mstatus, 8
    sw   s0, 0(s11)
    # done
    li   t0, 0x10000004
    li   t1, 0
    sw   t1, 0(t0)
2:  j 2b

    .align 2
handler:
    csrr a0, mcause
    blt  a0, zero, irq          # interrupt: bit 31 set
    sw   a0, 0(s11)             # exception: report cause
    csrr a1, mepc
    addi a1, a1, 4
    csrw mepc, a1
    mret
irq:
    sw   a0, 0(s11)
    addi s0, s0, 1
    li   a1, 0x10002000
    li   a2, -1
    sw   a2, 0xC(a1)            # mtimecmp = max: interrupt off
    sw   a2, 8(a1)
    mret
