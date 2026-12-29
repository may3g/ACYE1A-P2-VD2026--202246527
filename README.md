PROYECTO 2  -  Editor de imàgenes BMP en ARM64
Aplicaciòn de distintos filtros y esteganografìa en imàgenes.

Compilacion y ejecuciòn: 
aarch64-linux-gnu-as main.s -o main.o
aarch64-linux-gnu-as filtros.s -o filtros.o
aarch64-linux-gnu-ld main.o filtros.o -o main
qemu-aarch64 ./main

ò

make
make run
make clean
