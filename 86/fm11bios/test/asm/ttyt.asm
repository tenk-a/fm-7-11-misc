; TTYT.COM - console speed without the disk: 200 lines of 60 characters by INT 10h AH=0Eh, then 20 frames of 2000 cells written into the text
; VRAM (a frame ends at the first tick after it).  Prints "TTYT = tttt ffff ssss" (hex): the BIOS ticks of the two parts, the flushes of the
; frames in PTM counts (103 us: from the tick that starts a flush to its end)
        bits 16
        cpu 8086
        org 100h
        call ticks
        mov [t0], dx
        mov si, 200
.l:     mov cx, 60
        mov al, 'A'
.c:     push ax
        push cx
        mov ah, 0Eh
        mov bx, 7
        int 10h
        pop cx
        pop ax
        call next
        loop .c
        mov ax, 0E0Dh
        int 10h
        mov ax, 0E0Ah
        int 10h
        dec si
        jnz .l
        call ticks
        mov [t1], dx
        mov ax, 0B800h
        mov es, ax
        xor di, di
        mov ah, 0FEh
        int 10h
        mov [vs], es
        mov bp, 20
.f:     mov es, [vs]
        xor di, di
        mov cx, 2000
        mov ax, bp
        add al, 'A'
.w:     mov ah, 7
        stosw
        call next
        loop .w
        call ticks
        mov bx, dx
.t:     call ticks
        cmp dx, bx
        je .t
        sub dx, bx
        dec dx
        mov ax, 533
        mul dx
        mov cx, ax
        mov dx, 0FD3Ch
        in al, dx
        mov ah, al
        inc dx
        in al, dx
        sub cx, ax
        add cx, 533
        add [fsum], cx
        dec bp
        jnz .f
        call ticks
        mov [t2], dx
        mov si, msg
.m:     lodsb
        or al, al
        jz .e
        call putc
        jmp .m
.e:     mov ax, [t1]
        sub ax, [t0]
        call hex4
        mov al, ' '
        call putc
        mov ax, [t2]
        sub ax, [t1]
        call hex4
        mov al, ' '
        call putc
        mov ax, [fsum]
        call hex4
        mov al, 13
        call putc
        mov al, 10
        call putc
        int 20h
next:   inc ax
        cmp al, 'Z'
        jbe .r
        mov al, 'A'
.r:     ret
ticks:  xor ah, ah
        int 1Ah
        ret
hex4:   push ax
        mov al, ah
        call hexb
        pop ax
hexb:   push ax
        mov cl, 4
        shr al, cl
        call hexn
        pop ax
        and al, 0Fh
hexn:   add al, '0'
        cmp al, '9'
        jbe putc
        add al, 7
putc:   mov dl, al
        mov ah, 2
        int 21h
        ret
msg:    db 'TTYT = ', 0
t0:     dw 0
t1:     dw 0
t2:     dw 0
vs:     dw 0
fsum:   dw 0
