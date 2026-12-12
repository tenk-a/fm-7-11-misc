; VPOL.COM - 30000 times INT 10h AH=0Fh (a program that keeps asking the BIOS) on a still screen: the time shows what the clock tick costs.
; "VPOL 3" asks AH=03h, "VPOL L" only loops, "VPOL F" asks AH=0Fh with 0040:00F4h set (the tick leaves the screen alone)
        bits 16
        cpu 8086
        org 100h
        mov ax, 40h
        mov es, ax
        mov bl, [82h]
        cmp bl, 'F'
        jne .n
        mov byte [es:0F4h], 1
.n:     mov bp, 30000
.l:     cmp bl, 'L'
        je .d
        mov ah, 0Fh
        cmp bl, '3'
        jne .i
        mov ah, 03h
.i:     push bx
        xor bh, bh
        int 10h
        pop bx
        jmp short .e
.d:     mov cx, 20
.d2:    loop .d2
.e:     dec bp
        jnz .l
        mov byte [es:0F4h], 0
        ret
