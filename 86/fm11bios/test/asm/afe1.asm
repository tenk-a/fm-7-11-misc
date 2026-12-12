; AFE1.COM - which bit of $AFE1 is the "byte zero write" (see afe1.s09); 9 blocks, values 01 09 11 21 41 81 71 F9 F1; a key ends
        bits 16
        cpu 8086
        org 100h
        mov ax, 0003h
        int 10h
        mov ax, 0F302h
        int 10h                 ; Shift-JIS on: the graphic screen is cleared and shown
        mov si, code
        mov bp, 9700h
        mov bx, codelen
.mv:    mov dx, bx
        cmp dx, 96
        jbe .l
        mov dx, 96
.l:     mov di, buf
        mov al, 3Fh
        mov [di], al
        inc di
        mov cx, 8
        mov al, 'Y'
.y:     mov [di], al
        inc di
        loop .y
        mov byte [di], 91h
        mov byte [di + 1], 9Fh
        mov byte [di + 2], 0A0h
        mov ax, bp
        mov [di + 3], ah
        mov [di + 4], al
        mov byte [di + 5], 0
        mov [di + 6], dl
        mov byte [di + 7], 90h
        mov cx, 1Eh
        mov di, buf + 1Eh
        mov cx, dx
        rep movsb
        mov cx, di
        sub cx, buf
        push si
        push bx
        push dx
        mov si, buf
        call send
        pop dx
        pop bx
        pop si
        add bp, dx
        sub bx, dx
        jnz .mv
        ; JSR $9700
        mov di, buf
        mov cx, 20h
        xor al, al
.z:     mov [di], al
        inc di
        loop .z
        mov di, buf
        mov byte [di], 3Fh
        mov cx, 8
        mov al, 'Y'
        inc di
.y2:    mov [di], al
        inc di
        loop .y2
        mov byte [di], 93h
        mov byte [di + 1], 97h
        mov byte [di + 2], 00h
        mov byte [di + 3], 90h
        mov si, buf
        mov cx, 1Eh
        call send
        xor ax, ax
        int 16h
        mov ax, 0003h
        int 10h
        ret
; send CX bytes at DS:SI to the sub CPU (the halt protocol of the shim)
send:   xor ah, ah
        call swait
        mov dx, 0FD05h
        mov al, 80h
        out dx, al
        mov ah, 80h
        call swait
        mov dx, 0FC80h
        xor al, al
        out dx, al
        inc dx
        out dx, al
        inc dx
.c:     lodsb
        out dx, al
        inc dx
        loop .c
        mov dx, 0FD05h
        xor al, al
        out dx, al
        ret
swait:   push bx
        push cx
        push dx
        mov dx, 0FD05h
        mov bx, 16
.o:     xor cx, cx
.i:     in al, dx
        and al, 80h
        cmp al, ah
        je .ok
        loop .i
        dec bx
        jnz .o
.ok:    pop dx
        pop cx
        pop bx
        ret
code:   incbin "afe1.bin"
codelen equ $ - code
buf:
