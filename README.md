# Editor de imágenes BMP en ARM64

Proyecto 2 - Arquitectura de Computadores y Ensambladores 1, USAC

Nombre: _(tu nombre)_ · Carnet: _(tu carnet)_

## Índice

1. [Qué hace](#1-qué-hace)
2. [Archivos](#2-archivos)
3. [Compilar y ejecutar](#3-compilar-y-ejecutar)
4. [Cómo funciona el programa](#4-cómo-funciona-el-programa)
5. [Formato BMP](#5-formato-bmp)
6. [Filtros y fórmulas](#6-filtros-y-fórmulas)
7. [Impresión del primer píxel](#7-impresión-del-primer-píxel)
8. [Rutinas principales](#8-rutinas-principales)
9. [Validaciones y errores](#9-validaciones-y-errores)
10. [Pruebas](#10-pruebas)
11. [Lo que falta](#11-lo-que-falta)

## 1. Qué hace

Programa en ensamblador ARM64 que recibe un BMP de 24 bits sin compresión y le aplica un filtro: sepia, escala de grises o negativo. El resultado se guarda en un archivo nuevo y el original no se toca.

Todo se hace con enteros y desplazamientos de bits. No se usa punto flotante, NEON ni librerías de C. Para hablar con el sistema se usan llamadas al sistema de Linux (`read`, `write`, `openat`, `close` y `exit`).

## 2. Archivos

| Archivo | Qué tiene |
|---|---|
| `main.s` | Macros, arranque y menú, manejo del BMP (`cargar` y `guardar`) e impresión de textos y números |
| `filtros.s` | La rutina `filtrar` con sepia, gris y negativo, y las matrices de coeficientes |
| `Makefile` | Compila los dos archivos y los une en el ejecutable `main` |

## 3. Compilar y ejecutar

Se necesita:

```
sudo apt install binutils-aarch64-linux-gnu qemu-user make
```

Con make:

```
make
make run
```

Sin make:

```
aarch64-linux-gnu-as main.s -o main.o
aarch64-linux-gnu-as filtros.s -o filtros.o
aarch64-linux-gnu-ld main.o filtros.o -o main
qemu-aarch64 ./main
```

El programa pide la ruta absoluta del BMP (por ejemplo `/home/usuario/prueba.bmp`) y muestra el menú. Los resultados quedan en `sepia.bmp`, `gris.bmp` o `negativo.bmp`, en la carpeta desde donde se ejecuta.

## 4. Cómo funciona el programa

```mermaid
flowchart TD
    A["Pedir la ruta"] --> B{"¿Empieza con /?"}
    B -- "No" --> E["Error"]
    B -- "Sí" --> C["Cargar y validar el BMP"]
    C -- "Falla" --> E
    C -- "Bien" --> D["Menú"]
    D -- "1, 2 o 3" --> F["Imprimir primer píxel"]
    F --> G["Filtrar todos los píxeles"]
    G --> H["Guardar archivo nuevo"]
    H --> I["Recargar el original"]
    I --> D
    D -- "4 o 5" --> J["No disponible"]
    J --> D
    D -- "6" --> K["Salir"]
```

1. Se pide la ruta y se revisa que sea absoluta.
2. `cargar` abre el archivo, lo copia a un bloque de memoria de 16 MiB y valida la cabecera.
3. El menú lee la opción. Cada filtro usa la misma rutina `filtrar`, solo cambia el tipo (1 sepia, 2 gris, 3 negativo).
4. `guardar` escribe lo que hay en memoria en un archivo nuevo.
5. Se vuelve a cargar el original, porque el filtro ya cambió los bytes en memoria.

## 5. Formato BMP

La cabecera mide 54 bytes y los píxeles empiezan después. Los campos que usa el programa:

| Campo | Posición |
|---|---|
| Firma "BM" (`0x4D42`) | `0x00` |
| Dónde empiezan los píxeles | `0x0A` |
| Ancho | `0x12` |
| Alto | `0x16` |
| Bits por píxel (24) | `0x1C` |
| Compresión (0) | `0x1E` |

Los números se guardan con el byte menos significativo primero (little-endian). Cada píxel son 3 bytes en orden **B, G, R**.

Cada fila debe medir un múltiplo de 4 bytes, así que puede llevar de 0 a 3 bytes de relleno al final:

```
stride = (ancho * 3 + 3) AND 0xFFFFFFFC
```

Por ejemplo, con ancho 5: 15 bytes de píxeles + 1 de relleno = 16. Al pasar de una fila a otra se suma el stride completo para saltar el relleno.

## 6. Filtros y fórmulas

Sepia y gris usan una matriz de 3x3. Los coeficientes decimales se multiplican por 1024 y se redondean para trabajar con enteros. Al final se divide entre 1024 con un desplazamiento de 10 bits.

Para cada color nuevo:

1. Producto punto: `S = K1*R + K2*G + K3*B`
2. Redondeo: `S + 512`
3. División: `(S + 512) >> 10`
4. Límite: si pasa de 255, queda en 255

**Sepia**

```
R' = (402*R + 787*G + 194*B + 512) >> 10
G' = (357*R + 702*G + 172*B + 512) >> 10
B' = (279*R + 547*G + 134*B + 512) >> 10
```

Cada resultado se limita a 255.

**Escala de grises**

```
gris = (306*R + 601*G + 117*B + 512) >> 10
```

Se escribe el mismo valor en los tres canales. Los pesos suman 1024, así que nunca pasa de 255.

**Negativo**

```
canal' = canal XOR 0xFF      (igual que 255 - canal)
```

## 7. Impresión del primer píxel

Antes de recorrer la imagen, el programa imprime las cuentas del primer píxel. Ejemplo con el sepia:

```
== Primer pixel ==
Original: R=237 G=28 B=36
R:
  402*237 = 95274
  787*28 = 22036
  194*36 = 6984
  Suma = 124294
  +512 = 124806
  >>10 = 121
  Final (max 255) = 121
```

Lo mismo para G y B. El gris imprime una sola cuenta y el negativo imprime `255 - valor` por canal.

## 8. Rutinas principales

| Rutina | Qué hace |
|---|---|
| `cargar` | Abre la ruta, lee el archivo a memoria y valida la cabecera. Devuelve 0 si está bien y -1 si hay error |
| `guardar` | Crea el archivo cuyo nombre llega en `x0` y escribe la imagen |
| `filtrar` | Recorre fila por fila y píxel por píxel. En `x0` recibe el tipo de filtro |
| `ptxt` | Imprime un texto que termina en 0 |
| `pnum` | Imprime un número en decimal: divide entre 10, guarda cada resto como carácter y los escribe en orden |
| `traza_lineal` | Imprime las cuentas del primer píxel para sepia y gris |
| `traza_neg` | Imprime las cuentas del primer píxel para el negativo |

Las rutinas que usan `x19` a `x28` los guardan en la pila al empezar y los devuelven al terminar (convención AAPCS64).

## 9. Validaciones y errores

El programa muestra `Error` y no modifica nada cuando:

- La ruta no empieza con `/`
- El archivo no existe o no se puede abrir
- La firma no es "BM"
- No son 24 bits por píxel
- Tiene compresión
- El ancho o el alto no son mayores que 0
- El offset de los píxeles es menor que 54 o se pasa del tamaño del archivo
- No se puede crear el archivo de salida

## 10. Pruebas

### Entero contra decimal

Píxel de prueba R=237, G=28, B=36:

| Filtro | Canal | Con decimales | Con enteros (programa) |
|---|---|---|---|
| Sepia | R' | 121.48 | 121 |
| Sepia | G' | 107.97 | 108 |
| Sepia | B' | 84.13 | 84 |
| Gris | gris | 91.40 | 91 |
| Negativo | R', G', B' | 18, 227, 219 | 18, 227, 219 |

### Capturas

SEPIA:
<img width="1299" height="779" alt="imagen" src="https://github.com/user-attachments/assets/0bf86c2c-7d27-4be2-802d-1e716483a07c" />
GRISES:
<img width="1245" height="790" alt="imagen" src="https://github.com/user-attachments/assets/c080baa4-8170-4463-8d96-91156729798b" />
NEGATIVO:
<img width="1245" height="790" alt="imagen" src="https://github.com/user-attachments/assets/c078d83d-b81b-4af4-bbc8-6b80bd1a13b8" />



| Prueba | Captura |
|---|---|
| Menú principal | ![menu](capturas/menu.png) |
| Sepia con el primer píxel | ![sepia](capturas/sepia.png) |
| Escala de grises con el primer píxel | ![gris](capturas/gris.png) |
| Negativo con el primer píxel | ![negativo](capturas/negativo.png) |
| Imagen con ancho que no es múltiplo de 4 | ![padding](capturas/padding.png) |
| Ruta relativa | ![relativa](capturas/error_relativa.png) |
| Archivo que no existe | ![noexiste](capturas/error_noexiste.png) |
| Archivo que no es BMP | ![nobmp](capturas/error_nobmp.png) |

## 11. Lo que falta

Las opciones 4 (ocultar mensaje) y 5 (extraer mensaje) del menú todavía no están hechas. Si se eligen, el programa muestra `No disponible` y vuelve al menú.
