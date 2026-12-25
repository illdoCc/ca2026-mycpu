// SPDX-License-Identifier: MIT
# All routines preserve s0-s11 and sp. Clobber lists exclude output registers.
    .text

# Input: a0 = opcode, a1 = funct3, a2 = rd, a3 = rs1, a4 = imm (low 12 bits).
# Output: a0 = encoded I-type instruction.
# Clobbers: a1-a4.
    .globl quiz_mk_i
    .type quiz_mk_i, @function
quiz_mk_i:
    slli    a1, a1, 12
    slli    a2, a2, 7
    slli    a3, a3, 15
    slli    a4, a4, 20
    or      a0, a0, a1
    or      a2, a2, a3
    or      a0, a0, a4
    or      a0, a0, a2
    ret
    .size quiz_mk_i, .-quiz_mk_i

    .macro rs_fields opcode
    slli    a0, a0, 12
    slli    a1, a1, 15
    slli    a2, a2, 20
    ori     a0, a0, \opcode
    or      a1, a1, a2
    or      a0, a0, a1
    .endm

# Input: a0 = funct3, a1 = rs1, a2 = rs2, a3 = signed 12-bit imm.
# Output: a0 = encoded S-type store instruction (opcode 0x23).
# Clobbers: a1-a3, t0.
    .globl quiz_mk_s
    .type quiz_mk_s, @function
quiz_mk_s:
    rs_fields 0x23
    andi    t0, a3, 31
    andi    a3, a3, -32
    slli    t0, t0, 7
    slli    a3, a3, 20
    or      a0, a0, t0
    or      a0, a0, a3
    ret
    .size quiz_mk_s, .-quiz_mk_s

# Input: a0 = funct3, a1 = rs1, a2 = rs2, a3 = even byte offset -4096..4094.
# Output: a0 = encoded B-type branch instruction (opcode 0x63).
# Clobbers: a1-a3, t0-t1.
    .globl quiz_mk_b
    .type quiz_mk_b, @function
quiz_mk_b:
    rs_fields 0x63
    andi    t0, a3, 30
    slli    t1, a3, 20
    slli    t0, t0, 7
    or      a0, a0, t0
    # Offset bit 11 moves to instruction bit 7.
    bgez    t1, 1f
    ori     a0, a0, 128
1:
    andi    t0, a3, 0x7e0
    srli    a3, a3, 12
    slli    t0, t0, 20
    slli    a3, a3, 31
    or      a0, a0, t0
    or      a0, a0, a3
    ret
    .size quiz_mk_b, .-quiz_mk_b

# Input: a0 = rd, a1 = even byte offset in -1048576..1048574.
# Output: a0 = encoded J-type jal instruction (opcode 0x6f).
# Clobbers: a1, t0-t1.
    .globl quiz_mk_j
    .type quiz_mk_j, @function
quiz_mk_j:
    slli    a0, a0, 7
    # The signed J offset replicates bit 20 at bit 31.
    lui     t0, 0x800ff
    and     t0, a1, t0
    ori     a0, a0, 0x6f
    andi    t1, a1, 0x7fe
    or      a0, a0, t0
    slli    t1, t1, 20
    srli    a1, a1, 11
    andi    a1, a1, 1
    or      a0, a0, t1
    slli    a1, a1, 20
    or      a0, a0, a1
    ret
    .size quiz_mk_j, .-quiz_mk_j

# Input: a0 = opcode (0x37 or 0x17), a1 = rd, a2 = imm20 in 0..0xfffff.
# Output: a0 = encoded U-type lui or auipc instruction.
# Clobbers: a1-a2.
    .globl quiz_mk_u
    .type quiz_mk_u, @function
quiz_mk_u:
    slli    a1, a1, 7
    slli    a2, a2, 12
    or      a0, a0, a1
    or      a0, a0, a2
    ret
    .size quiz_mk_u, .-quiz_mk_u
