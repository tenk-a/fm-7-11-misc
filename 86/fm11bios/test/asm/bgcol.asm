; BGCOL.COM - the 8 background colours: row 2: blank cells with the background 0-7, row 4: the letter 'A' (white) on the same backgrounds,
; row 6: the 8 foreground colours (letter 'F' on black)
        bits 16
        cpu 8086
        org 100h
        mov ax, 0003h
        int 10h
        mov ax, 0B800h
        mov es, ax
        xor bl, bl
.l:     mov al, bl
        mov cl, 4
        shl al, cl
        mov ah, al                      ; the background in bits 4-6, the foreground 0
        mov dx, 0
        mov di, 160 * 2
        mov al, bl
        xor bh, bh
        shl bx, 1
        shl bx, 1
        add di, bx                      ; 2 cells per colour * 2 bytes
        shr bx, 1
        shr bx, 1
        mov al, ' '
        mov [es:di], ax
        mov [es:di + 2], ax
        mov byte [es:di + 160 * 2], 'A'
        mov byte [es:di + 160 * 2 + 1], ah
        or byte [es:di + 160 * 2 + 1], 7
        mov byte [es:di + 160 * 2 + 2], 'A'
        mov al, bl
        mov byte [es:di + 160 * 4], 'F'
        mov [es:di + 160 * 4 + 1], bl
        inc bl
        cmp bl, 8
        jb .l
        xor ah, ah
        int 16h
        ret
