// SPDX-License-Identifier: MIT
# All routines preserve s0-s11 and sp. Clobber lists exclude output registers.
    .text

# Input: a0 = unsigned a, a1 = unsigned b.
# Output: a0 = a * b modulo 2^32.
# Clobbers: a1, t0-t1.
    .globl quiz_mulu
    .type quiz_mulu, @function
quiz_mulu:
    mv      t0, a0
    li      a0, 0
    beqz    a1, 3f
    # Consume a nibble per pass, shifting the multiplicand only once.
1:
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
    bnez    a1, 1b
3:
    ret
    .size quiz_mulu, .-quiz_mulu

# Input: a0 = signed a, a1 = signed b; both in -32768..32767.
# Output: a0 = Q15 product, rounded to nearest with ties away from zero.
# Clobbers: a1-a2, t0-t1, ra; a2 holds the caller's return address.
    .globl quiz_qmul15
    .type quiz_qmul15, @function
quiz_qmul15:
    bgez    a1, 1f
    neg     a1, a1
    neg     a0, a0
1:
    # quiz_mulu preserves a2.
    mv      a2, ra
    jal     quiz_mulu
    # Bias negative products by one less to round ties away from zero.
    srai    t0, a0, 31
    lui     t1, 4
    add     a0, a0, t0
    add     a0, a0, t1
    srai    a0, a0, 15
    jr      a2
    .size quiz_qmul15, .-quiz_qmul15

# Input: a0 = unsigned dividend n, a1 = unsigned divisor d != 0.
# Output: a0 = n / d, a1 = n % d.
# Clobbers: t0-t2.
    .globl quiz_udivmod
    .type quiz_udivmod, @function
quiz_udivmod:
    li      t0, 1
    bne     a1, t0, 1f
    li      a1, 0
    ret
1:
    mv      t0, a1
    mv      a1, a0
    li      a0, 0
    bltu    a1, t0, 4f
    # Scale the divisor up without ever shifting out a set bit.
    li      t1, 1
    .irp n,16,8,4,2,1
    srli    t2, a1, \n
    bltu    t2, t0, 1f
    slli    t0, t0, \n
    slli    t1, t1, \n
1:
    .endr
2:
    bltu    a1, t0, 3f
    sub     a1, a1, t0
    or      a0, a0, t1
3:
    srli    t0, t0, 1
    srli    t1, t1, 1
    bnez    t1, 2b
4:
    ret
    .size quiz_udivmod, .-quiz_udivmod

# Input: a0 = unsigned x.
# Output: a0 = floor(sqrt(x)), a1 = x - a0 * a0.
# Clobbers: t0-t1.
    .globl quiz_isqrt
    .type quiz_isqrt, @function
quiz_isqrt:
    mv      a1, a0
    beqz    a0, 4f
    li      t0, 1 << 30
    # Skip groups of leading zero bit pairs.
    .irp n,16,8,4,2
    srli    t1, t0, (\n-2)
    bgeu    a1, t1, 1f
    srli    t0, t0, \n
1:
    .endr
    # The highest power of four always fits.
    sub     a1, a1, t0
    mv      a0, t0
    j       3f
2:
    add     t1, a0, t0
    srli    a0, a0, 1
    bltu    a1, t1, 3f
    sub     a1, a1, t1
    add     a0, a0, t0
3:
    srli    t0, t0, 2
    bnez    t0, 2b
4:
    ret
    .size quiz_isqrt, .-quiz_isqrt

# Input: a0 = signed a, a1 = signed b.
# Output: a0 = min(a, b).
# Clobbers: t0-t1; a1 is preserved.
    .globl quiz_smin
    .type quiz_smin, @function
quiz_smin:
    slt     t0, a1, a0
    xor     t1, a0, a1
    neg     t0, t0
    and     t0, t0, t1
    xor     a0, a0, t0
    ret
    .size quiz_smin, .-quiz_smin

# Input: a0 = nonzero unsigned v.
# Output: a0 = number of leading zero bits in v.
# Clobbers: t0-t1.
    .globl quiz_clz5
    .type quiz_clz5, @function
quiz_clz5:
    lui     t0, %hi(.Lclz8)
    addi    t0, t0, %lo(.Lclz8)
    .irp shift,24,16,8,0
    srli    t1, a0, \shift
    .if \shift
    beqz    t1, 1f
    .endif
    add     t1, t0, t1
    lbu     a0, 0(t1)
    .if \shift != 24
    addi    a0, a0, (24-\shift)
    .endif
    ret
1:
    .endr
    .size quiz_clz5, .-quiz_clz5

    .section .rodata
.Lclz8:
    .byte   8
    .irp n,0,1,2,3,4,5,6,7
    .fill   (1 << \n), 1, (7-\n)
    .endr
