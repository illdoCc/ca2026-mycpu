// SPDX-License-Identifier: MIT
# All routines preserve s0-s11 and restore sp. Clobber lists exclude outputs.
    .text

# Input: a0 = unsigned p, a1 = unsigned o.
# Output: a0 = 1197 * p + o modulo 2^32.
# Clobbers: t0-t1; a1 is preserved.
    .globl quiz_rank
    .type quiz_rank, @function
quiz_rank:
    # 1197 = 9 * (128 + 5).
    slli    t0, a0, 3
    add     t0, t0, a0
    slli    t1, t0, 2
    slli    a0, t0, 7
    add     t1, t1, t0
    add     a0, a0, a1
    add     a0, a0, t1
    ret
    .size quiz_rank, .-quiz_rank

    .macro slot reg
    slli    t0, \reg, 7
    slli    \reg, \reg, 1
    add     \reg, \reg, t0
    add     \reg, \reg, t1
    .endm

# Input: a0 = unsigned element index i.
# Output: a0 = quiz_states + 130 * i modulo 2^32.
# Clobbers: t0-t1.
    .globl quiz_slot
    .type quiz_slot, @function
quiz_slot:
    lui     t1, %hi(quiz_states)
    addi    t1, t1, %lo(quiz_states)
    slot    a0
    ret
    .size quiz_slot, .-quiz_slot

# Input: a0 = dst index, a1 = src index; both even and in 0..14.
# Output: none; copies 130 bytes from element src to element dst in quiz_states.
# Clobbers: a0-a1, t0-t1.
    .globl quiz_state_copy
    .type quiz_state_copy, @function
quiz_state_copy:
    beq     a0, a1, 1f
    lui     t1, %hi(quiz_states)
    addi    t1, t1, %lo(quiz_states)
    slot    a0
    slot    a1
    # Copy 128 aligned bytes in pairs, then the final halfword.
    .irp off,0,8,16,24,32,40,48,56,64,72,80,88,96,104,112,120
    lw      t0, \off(a1)
    lw      t1, (\off+4)(a1)
    sw      t0, \off(a0)
    sw      t1, (\off+4)(a0)
    .endr
    lhu     t0, 128(a1)
    sh      t0, 128(a0)
1:
    ret
    .size quiz_state_copy, .-quiz_state_copy

# Input: a0 = signed a, a1 = signed b in -4096..4096.
# Output: a0 = a * b modulo 2^32.
# Clobbers: a1, t0-t1; a2-a7 and t3 are preserved for quiz_net.
    .globl quiz_mul16
    .type quiz_mul16, @function
quiz_mul16:
    bgez    a1, 1f
    neg     a0, a0
    neg     a1, a1
1:
    mv      t0, a0
    li      a0, 0
    beqz    a1, 3f
    # Consume four multiplier bits per iteration.
.Lmul_loop:
    andi    t1, a1, 1
    beqz    t1, 2f
    add     a0, a0, t0
2:
    .irp bit,1,2,3
    andi    t1, a1, (1 << \bit)
    beqz    t1, 2f
    slli    t1, t0, \bit
    add     a0, a0, t1
2:
    .endr
    srli    a1, a1, 4
    slli    t0, t0, 4
    bnez    a1, .Lmul_loop
3:
    ret
    .size quiz_mul16, .-quiz_mul16

# Input: a0 = Q4.12 u in 0..4096, a1 = pointer to 58 int16_t parameters.
# Output: a0 = network sine estimate in Q4.12.
# Clobbers: a1-a7, t0-t1, t3, ra; t3 holds the caller's return address.
    .globl quiz_net
    .type quiz_net, @function
quiz_net:
    # quiz_mul16 clobbers only a0, a1, t0 and t1.
    mv      t3, ra
    mv      a2, a1
    mv      a3, a0
    lh      a4, 48(a2)
    addi    a5, a2, 16
    addi    a6, a2, 50
    slli    a4, a4, 12
.Lneuron:
    lh      a0, 0(a2)
    mv      a1, a3
    jal     quiz_mul16
    lh      t0, 16(a2)
    srai    a0, a0, 12
    add     a0, a0, t0
    # Clamp z + 4 in Q4.12 to the 32 interpolation intervals.
    li      t0, 16384
    add     a0, a0, t0
    li      t1, 32768
    bltu    a0, t1, 1f
    srai    a0, a0, 31
    not     a0, a0
    srli    a0, a0, 17
1:
    srli    t0, a0, 10
    slli    t0, t0, 1
    add     t0, t0, a6
    lh      a7, 0(t0)
    lh      t1, 2(t0)
    andi    a1, a0, 1023
    sub     a0, t1, a7
    jal     quiz_mul16
    srai    a1, a0, 10
    lh      a0, 32(a2)
    add     a1, a1, a7
    jal     quiz_mul16
    addi    a2, a2, 2
    add     a4, a4, a0
    bne     a2, a5, .Lneuron
    srai    a0, a4, 12
    jr      t3
    .size quiz_net, .-quiz_net

# Input: a0 = depth n in 0..200, a1 = arbitrary 32-bit x.
# Output: a0 = sum of (x XOR m) for m = 0..n, modulo 2^32.
# Clobbers: t0; preserves a1 and ra, using a 16-byte frame per nonzero level.
    .globl quiz_dfs
    .type quiz_dfs, @function
quiz_dfs:
    beqz    a0, 1f
    addi    sp, sp, -16
    xor     t0, a0, a1
    sw      ra, 12(sp)
    sw      t0, 8(sp)
    addi    a0, a0, -1
    jal     quiz_dfs
    lw      t0, 8(sp)
    lw      ra, 12(sp)
    add     a0, a0, t0
    addi    sp, sp, 16
    ret
1:
    mv      a0, a1
    ret
    .size quiz_dfs, .-quiz_dfs
