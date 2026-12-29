// ===== filtros.s: filtro sepia, escala de grises y negativo =====
.global filtrar

.section .data
.balign 4
m_sepia:   .word 402, 787, 194, 357, 702, 172, 279, 547, 134
m_gris:    .word 306, 601, 117

.balign 8
hdr_rgb:   .asciz "R:\n"
.balign 8
           .asciz "G:\n"
.balign 8
           .asciz "B:\n"
.balign 8
hdr_gris:  .asciz "R=G=B:\n"

.section .text

// ---------- filtrar: aplica el filtro a todos los pixeles ----------
// x0 = 1 sepia, 2 gris, 3 negativo
filtrar:
    stp x29, x30, [sp, #-16]!    // guarda tambien el retorno (porque llamamos a otras rutinas)
    stp x19, x20, [sp, #-16]!    // guarda los registros que vamos a usar
    stp x21, x22, [sp, #-16]!
    stp x23, x24, [sp, #-16]!
    stp x25, x26, [sp, #-16]!
    stp x27, x28, [sp, #-16]!

    mov w19, w0                  // tipo de filtro
    ldr x1, =imagen
    ldur w21, [x1, #0x12]        // ancho
    ldur w22, [x1, #0x16]        // alto
    ldur w23, [x1, #0x0A]        // donde empiezan los pixeles

    add w24, w21, w21, lsl #1    // stride = (ancho*3 + 3) redondeado a multiplo de 4
    add w24, w24, #3
    and w24, w24, #0xFFFFFFFC

    add x25, x1, x23             // inicio de la primera fila
    mov w26, #0                  // fila actual

    // imprime los pasos del primer pixel
    mov x3, x25
    cmp w19, #1
    b.eq t_sep
    cmp w19, #2
    b.eq t_gri
    mov x0, x25
    bl traza_neg
    b f_fila
t_sep:
    ldr x0, =m_sepia
    mov w1, #3
    ldr x2, =hdr_rgb
    bl traza_lineal
    b f_fila
t_gri:
    ldr x0, =m_gris
    mov w1, #1
    ldr x2, =hdr_gris
    bl traza_lineal

f_fila:
    mov x27, x25                 // pixel actual
    mov w28, #0                  // columna actual

f_pixel:
    ldrb w2, [x27]               // B
    ldrb w3, [x27, #1]           // G
    ldrb w4, [x27, #2]           // R

    cmp w19, #1
    b.eq f_sepia
    cmp w19, #2
    b.eq f_gris

    // negativo
    eor w2, w2, #0xFF
    eor w3, w3, #0xFF
    eor w4, w4, #0xFF
    strb w2, [x27]
    strb w3, [x27, #1]
    strb w4, [x27, #2]
    b f_sig

f_gris:
    mov w5, #306
    mul w6, w4, w5               // R * 306
    mov w5, #601
    madd w6, w3, w5, w6          // + G * 601
    mov w5, #117
    madd w6, w2, w5, w6          // + B * 117
    add w6, w6, #512
    lsr w6, w6, #10
    strb w6, [x27]
    strb w6, [x27, #1]
    strb w6, [x27, #2]
    b f_sig

f_sepia:
    mov w9, #255                 // tope

    mov w5, #402                 // R nuevo
    mul w6, w4, w5
    mov w5, #787
    madd w6, w3, w5, w6
    mov w5, #194
    madd w6, w2, w5, w6
    add w6, w6, #512
    lsr w6, w6, #10
    cmp w6, w9
    csel w10, w6, w9, ls

    mov w5, #357                 // G nuevo
    mul w6, w4, w5
    mov w5, #702
    madd w6, w3, w5, w6
    mov w5, #172
    madd w6, w2, w5, w6
    add w6, w6, #512
    lsr w6, w6, #10
    cmp w6, w9
    csel w11, w6, w9, ls

    mov w5, #279                 // B nuevo
    mul w6, w4, w5
    mov w5, #547
    madd w6, w3, w5, w6
    mov w5, #134
    madd w6, w2, w5, w6
    add w6, w6, #512
    lsr w6, w6, #10
    cmp w6, w9
    csel w12, w6, w9, ls

    strb w12, [x27]
    strb w11, [x27, #1]
    strb w10, [x27, #2]

f_sig:
    add x27, x27, #3             // siguiente pixel
    add w28, w28, #1
    cmp w28, w21
    b.lt f_pixel

    add x25, x25, x24            // siguiente fila (salta el relleno)
    add w26, w26, #1
    cmp w26, w22
    b.lt f_fila

    ldp x27, x28, [sp], #16      // devuelve los registros
    ldp x25, x26, [sp], #16
    ldp x23, x24, [sp], #16
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret
