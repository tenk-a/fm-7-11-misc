; KTIME.COM - the drawing speed of the kanji engine: 20 frames of 25 x 40 kanji, all of them different from the frame before; a frame ends at the first tick
; after it is written.  Prints the BIOS ticks (55 ms, hex) for the 20 frames.  Compare the builds with the old and the new fmkjeng.inc.
        bits 16
        cpu 8086
        org 100h
        mov ax, 0003h
        int 10h
        mov ax, 0F302h
        int 10h
        mov ax, 0B800h
        mov es, ax
        mov ax, 40h
        mov ds, ax
        mov bp, 20
        mov bx, [6Ch]           ; start
        mov dx, 0               ; frame number
.f:     xor di, di
        mov ch, 25
.r:     mov cl, 40
        mov si, dx
.c:     mov al, 88h
        mov ah, 07h
        mov [es:di], ax
        mov ax, si
        and al, 3Fh
        add al, 9Fh             ; trail 9F..DE
        cmp al, 0FDh
        jb .t
        mov al, 9Fh
.t:     mov ah, 07h
        mov [es:di + 2], ax
        add di, 4
        inc si
        dec cl
        jnz .c
        dec ch
        jnz .r
        inc dx
        mov ax, [6Ch]           ; wait for the next tick
.w:     cmp ax, [6Ch]
        je .w
        dec bp
        jnz .f
        mov ax, [6Ch]
        sub ax, bx
        push cs
        pop ds
        push ax
        mov ax, 0003h
        int 10h
        pop ax
        call hex4
        xor ax, ax
        int 16h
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
        jbe .p
        add al, 7
.p:     mov dl, al
        mov ah, 2
        int 21h
        ret
