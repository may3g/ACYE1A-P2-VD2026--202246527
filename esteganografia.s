// ===== esteganografia.s: ocultar y extraer mensajes en LSB de los pixeles =====
.global ocultar_lsb
.global extraer_lsb

.section .text

// ============================================================
// ocultar_lsb: oculta un mensaje en los LSB de los pixeles
// Entradas:
//   x0 = direccion del mensaje (cadena terminada en 0)
// Salida:
//   x0 = 0 si OK, -1 si no cabe o error
// ============================================================
ocultar_lsb:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    stp x23, x24, [sp, #-16]!

    mov x19, x0                  // guardar direccion del mensaje

    // Calcular longitud del mensaje (incluyendo el 0 final)
    mov w20, #0                  // w20 = longitud (con 0)
ol_len:
    ldrb w2, [x19, x20]
    cbz w2, ol_len_fin
    add w20, w20, #1
    b ol_len
ol_len_fin:
    add w20, w20, #1             // incluir terminador 0

    // Verificar capacidad: bytes de matriz >= w20 * 8
    ldr x1, =imagen
    ldur w2, [x1, #0x12]         // ancho
    ldur w3, [x1, #0x16]         // alto
    add w4, w2, w2, lsl #1       // ancho * 3
    add w4, w4, #3
    and w4, w4, #0xFFFFFFFC      // stride
    mul w4, w4, w3               // bytes de matriz = stride * alto
    lsl w5, w20, #3              // bytes necesarios = longitud * 8
    cmp w4, w5
    b.lt ol_sin_cap

    // Recorrer pixeles y esconder bits
    ldur w6, [x1, #0x0A]         // offset de los pixeles
    add x10, x1, x6              // x10 = inicio de pixeles
    mov w21, #0                  // indice del mensaje
    mov w22, #0                  // bit actual (0..7)
    mov w23, #0                  // byte de imagen actual

ol_loop:
    cmp w21, w20
    b.ge ol_ok

    ldrb w11, [x10, x23]         // byte de imagen
    ldrb w12, [x19, w21]         // byte del mensaje
    lsr w12, w12, w22            // extraer bit w22
    and w12, w12, #1

    and w11, w11, #0xFE          // limpiar LSB
    orr w11, w11, w12            // poner el bit
    strb w11, [x10, x23]         // guardar byte modificado

    add w22, w22, #1
    cmp w22, #8
    b.lt ol_sig
    mov w22, #0
    add w21, w21, #1
ol_sig:
    add w23, w23, #1
    b ol_loop

ol_sin_cap:
    mov x0, #-1
    b ol_ret

ol_ok:
    mov x0, #0

ol_ret:
    ldp x23, x24, [sp], #16
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

// ============================================================
// extraer_lsb: lee los LSB de los pixeles y reconstruye el mensaje
// Entradas:
//   x0 = direccion del buffer de salida (donde se guarda el mensaje)
//   x1 = tamano maximo del buffer
// Salida:
//   x0 = cantidad de caracteres extraidos (sin contar el 0)
//       0 si no se encontro nada (terminador en el primer byte)
// ============================================================
extraer_lsb:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!

    mov x19, x0                  // buffer de salida
    mov w20, w1                  // tamano maximo

    ldr x1, =imagen
    ldur w2, [x1, #0x0A]         // offset
    add x10, x1, x2              // inicio de pixeles

    mov w21, #0                  // indice de salida
    mov w22, #0                  // bits acumulados (0..7)
    mov w23, #0                  // caracter en construccion
    mov w24, #0                  // byte de imagen actual

ex_loop:
    cmp w21, w20
    b.ge ex_fin

    ldrb w11, [x10, w24]         // byte de imagen
    and w11, w11, #1             // extraer LSB
    lsl w23, w23, #1             // hacer hueco
    orr w23, w23, w11            // insertar el bit
    add w22, w22, #1
    cmp w22, #8
    b.lt ex_sig
    // caracter completo
    cmp w23, #0
    b.eq ex_fin                  // terminador -> fin
    strb w23, [x19, w21]
    add w21, w21, #1
    mov w22, #0
    mov w23, #0
ex_sig:
    add w24, w24, #1
    b ex_loop

ex_fin:
    strb wzr, [x19, w21]         // terminador 0 al final del buffer
    mov x0, x21                  // devolver cantidad extraida

    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret
// ===== esteganografia.s: ocultar y extraer mensajes en LSB de los pixeles =====
.global ocultar_lsb
.global extraer_lsb

.section .text

ocultar_lsb:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    stp x23, x24, [sp, #-16]!

    mov x19, x0

    mov w20, #0
ol_len:
    ldrb w2, [x19, x20]
    cbz w2, ol_len_fin
    add w20, w20, #1
    b ol_len
ol_len_fin:
    add w20, w20, #1             // incluir terminador 0

    ldr x1, =imagen
    ldur w2, [x1, #0x12]         // ancho
    ldur w3, [x1, #0x16]         // alto
    add w4, w2, w2, lsl #1
    add w4, w4, #3
    and w4, w4, #0xFFFFFFFC      // stride
    mul w4, w4, w3               // bytes de matriz
    lsl w5, w20, #3              // bytes necesarios
    cmp w4, w5
    b.lt ol_sin_cap

    ldur w6, [x1, #0x0A]         // offset
    add x10, x1, x6
    mov w21, #0                  // indice del mensaje
    mov w22, #0                  // bit actual
    mov w23, #0                  // byte de imagen actual

ol_loop:
    cmp w21, w20
    b.ge ol_ok

    ldrb w11, [x10, x23]
    ldrb w12, [x19, w21]
    lsr w12, w12, w22
    and w12, w12, #1

    and w11, w11, #0xFE
    orr w11, w11, w12
    strb w11, [x10, x23]

    add w22, w22, #1
    cmp w22, #8
    b.lt ol_sig
    mov w22, #0
    add w21, w21, #1
ol_sig:
    add w23, w23, #1
    b ol_loop

ol_sin_cap:
    mov x0, #-1
    b ol_ret

ol_ok:
    mov x0, #0

ol_ret:
    ldp x23, x24, [sp], #16
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

extraer_lsb:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!

    mov x19, x0
    mov w20, w1

    ldr x1, =imagen
    ldur w2, [x1, #0x0A]
    add x10, x1, x2

    mov w21, #0                  // indice de salida
    mov w22, #0                  // bits acumulados
    mov w23, #0                  // caracter en construccion
    mov w24, #0                  // byte de imagen actual

ex_loop:
    cmp w21, w20
    b.ge ex_fin

    ldrb w11, [x10, w24]
    and w11, w11, #1
    lsl w23, w23, #1
    orr w23, w23, w11
    add w22, w22, #1
    cmp w22, #8
    b.lt ex_sig
    cmp w23, #0
    b.eq ex_fin
    strb w23, [x19, w21]
    add w21, w21, #1
    mov w22, #0
    mov w23, #0
ex_sig:
    add w24, w24, #1
    b ex_loop

ex_fin:
    strb wzr, [x19, w21]
    mov x0, x21

    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret
