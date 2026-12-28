.section .data
msg_ruta: .ascii "ruta absoluta: "
len_ruta = . - msg_ruta
msg_err:  .ascii "ruta o bmp invalido\n"
len_err = . - msg_err
msg_ok:   .ascii "valido, imagen cargada\n"
len_ok = . - msg_ok
salida:   .asciz "salida.bmp"
msg_fin:  .ascii "creado\n"
len_fin = . - msg_fin

.section .bss
ruta:   .skip 256
imagen: .skip 16777216            // 8 MB

.section .text
.global _start
_start:
    // pedir la ruta
    mov x0, #1
    ldr x1, = msg_ruta
    mov x2, #len_ruta
    mov x8, #64
    svc #0

    mov x0, #0
    ldr x1, = ruta
    mov x2, #255
    mov x8, #63
    svc #0
    ldr x1, = ruta
    sub x0, x0, #1
    strb wzr, [x1, x0]

    ldrb w2, [x1]
    cmp w2, #'/'
    b.ne error

    mov x0, #-100
    ldr x1, = ruta
    mov x2, #0
    mov x8, #56
    svc #0
    cmp x0, #0
    b.lt error
    mov x19, x0

    mov x0, x19
    ldr x1, = imagen
    ldr x2, = 16777216
    mov x8, #63
    svc #0
    mov x20, x0

    mov x0, x19
    mov x8, #57
    svc #0

    cmp x20, #54
    b.lt error
    ldr x1, = imagen

    ldrh w2, [x1]
    mov w3, #0x4D42
    cmp w2, w3
    b.ne error

    ldrh w2, [x1, #0x1C]
    cmp w2, #24
    b.ne error

    ldur w2, [x1, #0x1E]
    cbnz w2, error

    ldur w2, [x1, #0x12]
    cmp w2, #0
    b.le error

    ldur w2, [x1, #0x16]
    cmp w2, #0
    b.le error

        // datos de la imagen
    ldr x1, =imagen
    ldur w21, [x1, #0x12]        // ancho
    ldur w22, [x1, #0x16]        // alto
    ldur w23, [x1, #0x0A]        // donde empiezan los píxeles

    // stride = (ancho*3 + 3) redondeado a múltiplo de 4
    add w24, w21, w21, lsl #1    // ancho * 3
    add w24, w24, #3
    and w24, w24, #0xFFFFFFFC

    add x25, x1, x23             // x25 = inicio de la primera fila
    mov w26, #0                  // contador de filas

fila:
    mov x27, x25                 // x27 = píxel actual
    mov w28, #0                  // contador de columnas

pixel:
    ldrb w2, [x27]               // B
    ldrb w3, [x27, #1]           // G
    ldrb w4, [x27, #2]           // R
    mov w9, #255                 // tope

    // nuevo R = 402R + 787G + 194B
    mov w5, #402
    mul w6, w4, w5
    mov w5, #787
    madd w6, w3, w5, w6
    mov w5, #194
    madd w6, w2, w5, w6
    add w6, w6, #512
    lsr w6, w6, #10
    cmp w6, w9
    csel w10, w6, w9, ls         // si pasa de 255, usa 255

    // nuevo G = 357R + 702G + 172B
    mov w5, #357
    mul w6, w4, w5
    mov w5, #702
    madd w6, w3, w5, w6
    mov w5, #172
    madd w6, w2, w5, w6
    add w6, w6, #512
    lsr w6, w6, #10
    cmp w6, w9
    csel w11, w6, w9, ls

    // nuevo B = 279R + 547G + 134B
    mov w5, #279
    mul w6, w4, w5
    mov w5, #547
    madd w6, w3, w5, w6
    mov w5, #134
    madd w6, w2, w5, w6
    add w6, w6, #512
    lsr w6, w6, #10
    cmp w6, w9
    csel w12, w6, w9, ls

    strb w12, [x27]              // B nuevo
    strb w11, [x27, #1]          // G nuevo
    strb w10, [x27, #2]          // R nuevo

    add x27, x27, #3             // siguiente píxel
    add w28, w28, #1
    cmp w28, w21
    b.lt pixel

    add x25, x25, x24            // siguiente fila (salta el padding)
    add w26, w26, #1
    cmp w26, w22
    b.lt fila

    // guardar salida.bmp
    mov x0, #-100
    ldr x1, =salida
    mov x2, #0x241               // escribir + crear + borrar contenido previo
    mov x3, #0x1A4               // permisos 644
    mov x8, #56
    svc #0
    cmp x0, #0
    b.lt error
    mov x19, x0

    mov x0, x19
    ldr x1, =imagen
    mov x2, x20                  // mismos bytes que leímos
    mov x8, #64
    svc #0

    mov x0, x19
    mov x8, #57
    svc #0

    mov x0, #1
    ldr x1, =msg_fin
    mov x2, #len_fin
    mov x8, #64
    svc #0
    b salir

error:
    mov x0, #1
    ldr x1, = msg_err
    mov x2, #len_err
    mov x8, #64
    svc #0

salir:
    mov x0, #0
    mov x8, #93
    svc #0
