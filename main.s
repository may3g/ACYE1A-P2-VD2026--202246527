// ===== programa principal =====
// Los filtros estan en filtros.s
// La esteganografia (ocultar/extraer) esta en esteganografia.s

// ============================================================
// MACROS
// ============================================================
.macro imprimir texto, largo
    mov x0, #1
    ldr x1, =\texto
    mov x2, #\largo
    mov x8, #64                  // write
    svc #0
.endm

.macro txt etiqueta              // imprime un texto terminado en 0
    ldr x0, =\etiqueta
    bl ptxt
.endm

.macro num reg                   // imprime un numero
    mov w0, \reg
    bl pnum
.endm

.macro producto desp, valor
    ldr w9, [x28, #\desp]
    madd w24, w9, \valor, w24    // acumula
    txt t_sp2
    ldr w0, [x28, #\desp]
    bl pnum
    txt t_por
    mov w0, \valor
    bl pnum
    txt t_igual
    ldr w9, [x28, #\desp]
    mul w0, w9, \valor
    bl pnum
    txt t_nl
.endm

.macro canal titulo, valor
    txt \titulo
    num \valor
    txt t_igual
    mov w0, \valor
    eor w0, w0, #0xFF            // 255 - valor
    bl pnum
    txt t_nl
.endm


// ============================================================
// MAIN: arranque y menu
// ============================================================
.section .data
msg_ruta:  .ascii "Ruta absoluta: "
len_ruta = . - msg_ruta

msg_menu:  .ascii "\n==== MENU PRINCIPAL ====\n1. Aplicar filtro sepia\n2. Aplicar escala de grises\n3. Aplicar negativo fotografico\n4. Ocultar mensaje en la imagen\n5. Extraer mensaje de la imagen\n6. Salir\n========================\nSeleccione una opcion: "
len_menu = . - msg_menu

msg_err:   .ascii "Error\n"
len_err = . - msg_err
msg_fin:   .ascii "Creado\n"
len_fin = . - msg_fin

out_sepia: .asciz "sepia.bmp"
out_gris:  .asciz "gris.bmp"
out_neg:   .asciz "negativo.bmp"

out_oculto:   .asciz "oculto.bmp"
msg_oculto:   .ascii "Mensaje a ocultar: "
len_oculto =  . - msg_oculto
msg_extrae:   .ascii "\nMensaje extraido: "
len_extrae =  . - msg_extrae
msg_guardado: .ascii "Imagen con mensaje guardada en oculto.bmp\n"
len_guardado = . - msg_guardado
msg_nada:     .ascii "No se encontro mensaje oculto\n"
len_nada =    . - msg_nada
msg_cap:      .ascii "Error: la imagen es muy pequena para el mensaje\n"
len_cap =     . - msg_cap

.section .bss
opcion:   .skip 16
mensaje:  .skip 2048
extraido: .skip 2048

.section .text
.global _start

// ---------- programa principal ----------
_start:
    imprimir msg_ruta, len_ruta

    mov x0, #0
    ldr x1, =ruta
    mov x2, #100
    mov x8, #63                  // read
    svc #0
    cmp x0, #1
    b.lt error
    ldr x1, =ruta
    sub x0, x0, #1
    strb wzr, [x1, x0]           // Enter -> 0

    ldrb w2, [x1]
    cmp w2, #'/'
    b.ne error

    bl cargar
    cmp x0, #0
    b.ne error

menu:
    imprimir msg_menu, len_menu
    mov x0, #0
    ldr x1, =opcion
    mov x2, #16
    mov x8, #63
    svc #0
    ldr x1, =opcion
    ldrb w2, [x1]

    cmp w2, #'1'
    b.eq op_sepia
    cmp w2, #'2'
    b.eq op_gris
    cmp w2, #'3'
    b.eq op_neg
    cmp w2, #'4'
    b.eq ocultar
    cmp w2, #'5'
    b.eq extraer
    cmp w2, #'6'
    b.eq salir
    b menu

op_sepia:
    mov x20, #1
    ldr x21, =out_sepia
    b aplicar
op_gris:
    mov x20, #2
    ldr x21, =out_gris
    b aplicar
op_neg:
    mov x20, #3
    ldr x21, =out_neg
    b aplicar

aplicar:
    mov x0, x20                  // que filtro
    bl filtrar
    mov x0, x21                  // nombre del archivo de salida
    bl guardar
    cmp x0, #0
    b.ne error
    imprimir msg_fin, len_fin
    bl cargar                    // recarga el original
    b menu

// ---------- ocultar mensaje (opcion 4) ----------
ocultar:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!

    imprimir msg_oculto, len_oculto
    mov x0, #0
    ldr x1, =mensaje
    mov x2, #2048
    mov x8, #63                  // read
    svc #0
    cmp x0, #1
    b.lt ocultar_err

    // limpiar Enter final
    ldr x1, =mensaje
    sub x0, x0, #1
    strb wzr, [x1, x0]

    // llamar al modulo de esteganografia
    ldr x0, =mensaje
    bl ocultar_lsb
    cmp x0, #0
    b.ne ocultar_cap

    // guardar la imagen en oculto.bmp
    ldr x0, =out_oculto
    bl guardar
    cmp x0, #0
    b.ne ocultar_err

    imprimir msg_guardado, len_guardado
    bl cargar                    // recargar original
    b ocultar_ret

ocultar_cap:
    imprimir msg_cap, len_cap
    b ocultar_ret

ocultar_err:
    imprimir msg_err, len_err

ocultar_ret:
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    b menu

// ---------- extraer mensaje (opcion 5) ----------
extraer:
    stp x29, x30, [sp, #-16]!

    ldr x0, =extraido
    mov x1, #2048
    bl extraer_lsb
    cmp x0, #0
    b.eq extraer_nada

    imprimir msg_extrae, len_extrae
    ldr x0, =extraido
    bl ptxt
    b extraer_ret

extraer_nada:
    imprimir msg_nada, len_nada

extraer_ret:
    ldp x29, x30, [sp], #16
    b menu

error:
    imprimir msg_err, len_err

salir:
    mov x0, #0
    mov x8, #93                  // exit
    svc #0

// ============================================================
// BMP: cargar, validar y guardar
// ============================================================
.global imagen

.section .bss
ruta:    .skip 100
tam:     .skip 8
imagen:  .skip 16777216

.section .text

// ---------- cargar: abre la ruta, lee el BMP y valida la cabecera ----------
// devuelve x0 = 0 si todo bien, -1 si hay error
cargar:
    mov x0, #-100
    ldr x1, =ruta
    mov x2, #0
    mov x3, #0
    mov x8, #56                  // openat
    svc #0
    cmp x0, #0
    b.lt cargar_err
    mov x9, x0                   // descriptor

    mov x0, x9
    ldr x1, =imagen
    ldr x2, =16777216
    mov x8, #63                  // read
    svc #0
    mov x10, x0                  // bytes leidos

    mov x0, x9
    mov x8, #57                  // close
    svc #0

    ldr x11, =tam
    str x10, [x11]

    cmp x10, #54
    b.lt cargar_err
    ldr x1, =imagen

    ldrh w2, [x1]                // firma "BM"
    mov w3, #0x4D42
    cmp w2, w3
    b.ne cargar_err

    ldrh w2, [x1, #0x1C]         // 24 bits
    cmp w2, #24
    b.ne cargar_err

    ldur w2, [x1, #0x1E]         // sin compresion
    cbnz w2, cargar_err

    ldur w2, [x1, #0x12]         // ancho > 0
    cmp w2, #0
    b.le cargar_err

    ldur w2, [x1, #0x16]         // alto > 0
    cmp w2, #0
    b.le cargar_err

    ldur w2, [x1, #0x0A]         // offset de los pixeles
    cmp w2, #54
    b.lt cargar_err
    cmp x2, x10
    b.ge cargar_err

    ldur w2, [x1, #0x12]         // ancho
    add w3, w2, w2, lsl #1
    add w3, w3, #3
    and w3, w3, #0xFFFFFFFC      // stride
    ldur w4, [x1, #0x16]         // alto
    umull x3, w3, w4             // bytes de la matriz = stride * alto
    ldur w5, [x1, #0x0A]         // offset de los pixeles
    cmp w5, #54
    b.lt cargar_err
    add x3, x3, x5               // offset + matriz = tamano que debe tener el archivo
    cmp x3, x10
    b.hi cargar_err

    mov x0, #0
    ret
cargar_err:
    mov x0, #-1
    ret

// ---------- escribe la imagen en el archivo cuyo nombre viene en x0 ----------
guardar:
    mov x1, x0                   // nombre
    mov x0, #-100
    mov x2, #0x241               // escribir + crear + borrar contenido previo
    mov x3, #0x1A4               // permisos 644
    mov x8, #56                  // openat
    svc #0
    cmp x0, #0
    b.lt guardar_err
    mov x9, x0                   // descriptor

    mov x0, x9
    ldr x1, =imagen
    ldr x11, =tam
    ldr x2, [x11]
    mov x8, #64                  // write
    svc #0

    mov x0, x9
    mov x8, #57                  // close
    svc #0

    mov x0, #0
    ret

guardar_err:
    mov x0, #-1
    ret

// ============================================================
// IMPRIMIR: textos, numeros y traza del primer pixel
// ============================================================
.global traza_lineal
.global traza_neg

.section .data
t_orig:    .asciz "\n== Primer pixel ==\nOriginal: R="
t_g:       .asciz " G="
t_b:       .asciz " B="
t_nl:      .asciz "\n"
t_sp2:     .asciz "  "
t_por:     .asciz "*"
t_igual:   .asciz " = "
t_suma:    .asciz "  Suma = "
t_mas:     .asciz "  +512 = "
t_shift:   .asciz "  >>10 = "
t_final:   .asciz "  Final (max 255) = "
t_cr:      .asciz "R: 255 - "
t_cg:      .asciz "G: 255 - "
t_cb:      .asciz "B: 255 - "

.section .bss
numbuf:  .skip 24

.section .text

// ---------- ptxt: imprime el texto terminado en 0 cuya direccion viene en x0 ----------
ptxt:
    mov x1, x0
    mov x2, #0
pt_len:
    ldrb w3, [x1, x2]
    cbz w3, pt_fin
    add x2, x2, #1
    b pt_len
pt_fin:
    mov x0, #1
    mov x8, #64
    svc #0
    ret

// ---------- pnum: imprime en decimal el numero que viene en x0 ----------
pnum:
    ldr x9, =numbuf
    add x9, x9, #20
    mov x10, x9
    mov x11, #10
pn_loop:
    udiv x12, x0, x11
    msub x13, x12, x11, x0
    add x13, x13, #'0'
    sub x9, x9, #1
    strb w13, [x9]
    mov x0, x12
    cbnz x0, pn_loop
    mov x1, x9
    sub x2, x10, x9
    mov x0, #1
    mov x8, #64
    svc #0
    ret

// ---------- traza_lineal: muestra la cuenta del primer pixel (sepia o gris) ----------
// x0 = matriz, w1 = cantidad de filas, x2 = textos de cada fila, x3 = primer pixel
traza_lineal:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    stp x23, x24, [sp, #-16]!
    stp x25, x26, [sp, #-16]!
    stp x27, x28, [sp, #-16]!
    mov x19, x0
    mov w20, w1
    mov x21, x2
    ldrb w27, [x3]               // B
    ldrb w26, [x3, #1]           // G
    ldrb w25, [x3, #2]           // R

    txt t_orig
    num w25
    txt t_g
    num w26
    txt t_b
    num w27
    txt t_nl

    mov w23, #0
tl_fila:
    add x0, x21, x23, lsl #3
    bl ptxt
    mov x9, #12
    madd x28, x23, x9, x19
    mov w24, #0
    producto 0, w25
    producto 4, w26
    producto 8, w27

    txt t_suma
    num w24
    txt t_nl
    add w24, w24, #512
    txt t_mas
    num w24
    txt t_nl
    lsr w24, w24, #10
    txt t_shift
    num w24
    txt t_nl
    mov w9, #255
    cmp w24, w9
    csel w24, w24, w9, ls
    txt t_final
    num w24
    txt t_nl

    add w23, w23, #1
    cmp w23, w20
    b.lt tl_fila

    ldp x27, x28, [sp], #16
    ldp x25, x26, [sp], #16
    ldp x23, x24, [sp], #16
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

// ---------- traza_neg: muestra la cuenta del primer pixel (negativo) ----------
// x0 = primer pixel
traza_neg:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    ldrb w22, [x0]               // B
    ldrb w21, [x0, #1]           // G
    ldrb w20, [x0, #2]           // R

    txt t_orig
    num w20
    txt t_g
    num w21
    txt t_b
    num w22
    txt t_nl

    canal t_cr, w20
    canal t_cg, w21
    canal t_cb, w22

    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret
