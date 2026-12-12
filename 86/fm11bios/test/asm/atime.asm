; ATIME.COM - the drawing speed with ASCII only: 20 frames of 25 x 80 cells, all different from the frame before; a frame ends at the first tick after it
; is written.  Prints the BIOS ticks (hex).  "atime" = FM font mode as booted, "atime x" = after INT 10h AX=0F302h (Shift-JIS on, no kanji written)
        bits 16
        cpu 8086
        org 100h
        mov al, [80h]
        mov bl, al
        mov ax, 0003h
        int 10h
        or bl, bl
        jz .nk
        mov ax, 0F302h
        int 10h
.nk:    mov ax, 0B800h
        mov es, ax
        mov ax, 40h
        mov ds, ax
        mov bp, 20
        mov bx, [6Ch]
        mov dx, 0
.f:     xor di, di
        mov cx, 2000
        mov si, dx
.c:     mov ax, si
        and al, 3Fh
        add al, 30h
        mov ah, 07h
        mov [es:di], ax
        add di, 2
        inc si
        loop .c
        inc dx
        mov ax, [6Ch]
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
