// SPDX-License-Identifier: MIT
# All routines preserve s0-s11 and sp. Clobber lists exclude output registers.
    .text

# Input: a0 = binary32 bit pattern, excluding NaNs.
# Output: a0 = zero-extended BF16 pattern, rounded to nearest, ties to even.
# Clobbers: t0-t1.
    .globl quiz_f32_to_bf16
    .type quiz_f32_to_bf16, @function
quiz_f32_to_bf16:
    # At a tie, only an odd retained half rounds up.
    srli    t0, a0, 16
    li      t1, 0x7fff
    andi    t0, t0, 1
    add     a0, a0, t1
    add     a0, a0, t0
    srli    a0, a0, 16
    ret
    .size quiz_f32_to_bf16, .-quiz_f32_to_bf16

# Input: a0 = signed angle in units of 1/1024 quarter turn.
# Output: a0 = folded angle in 0..1024, a1 = sine sign bit (1 means negative).
# Clobbers: t0.
    .globl quiz_fold
    .type quiz_fold, @function
quiz_fold:
    srli    a1, a0, 11
    andi    a0, a0, 2047
    andi    a1, a1, 1
    li      t0, 1024
    bleu    a0, t0, 1f
    addi    a0, a0, -2048
    neg     a0, a0
1:
    ret
    .size quiz_fold, .-quiz_fold

# Input: a0 = unsigned x, a1 = unsigned y; x * y < 2^32.
# Output: a0 = floor(x * y / 2^15).
# Clobbers: a1, t0-t1; a2-a3 are preserved for quiz_sinq.
    .globl quiz_mulq15
    .type quiz_mulq15, @function
quiz_mulq15:
    mv      t0, a0
    bgeu    a0, a1, .Lmul
    mv      t0, a1
    mv      a1, a0
    # Multiply t0 by a1, preserving a2-a3 for sinq.
.Lmul:
    li      a0, 0
    beqz    a1, 3f
    # A 10-bit block covers x below the quarter-turn endpoint.
1:
    andi    t1, a1, 1
    beqz    t1, 2f
    add     a0, a0, t0
2:
    .irp bit,1,2,3,4,5,6,7,8,9
    .if \bit == 4
    srli    t1, a1, 4
    beqz    t1, 3f
    .endif
    andi    t1, a1, (1 << \bit)
    beqz    t1, 2f
    slli    t1, t0, \bit
    add     a0, a0, t1
2:
    .endr
    srli    a1, a1, 10
    slli    t0, t0, 10
    bnez    a1, 1b
3:
    srli    a0, a0, 15
    ret
    .size quiz_mulq15, .-quiz_mulq15

# Input: a0 = quarter-turn angle x in 0..1024.
# Output: a0 = quiz sine polynomial P(x / 1024) in Q15, in 0..32768.
# Clobbers: a1-a3, t0-t1; a3 saves ra, restored before the final tail call.
    .globl quiz_sinq
    .type quiz_sinq, @function
quiz_sinq:
    # u = x << 5. Cancel powers of two before the first and last products.
    mv      a2, a0
    mv      a3, ra
    mv      a1, a0
    slli    t0, a0, 10
    jal     .Lmul

    # C = 9 * (256 - 4) + 1.
    slli    t0, a0, 8
    slli    t1, a0, 2
    sub     t0, t0, t1
    slli    t1, t0, 3
    add     t0, t0, a0
    add     t0, t0, t1
    srli    t0, t0, 15
    li      t1, 20922
    mv      a1, a0
    sub     t0, t1, t0
    jal     .Lmul
    li      t0, 51421
    sub     t0, t0, a0
    slli    t0, t0, 5
    mv      a1, a2
    mv      ra, a3
    j       .Lmul
    .size quiz_sinq, .-quiz_sinq
