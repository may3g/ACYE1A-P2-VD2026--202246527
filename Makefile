AS = aarch64-linux-gnu-as
LD = aarch64-linux-gnu-ld
OBJ = main.o filtros.o

main: $(OBJ)
	$(LD) $(OBJ) -o main

%.o: %.s
	$(AS) $< -o $@

run: main
	qemu-aarch64 ./main

clean:
	rm -f *.o main

.PHONY: run clean
