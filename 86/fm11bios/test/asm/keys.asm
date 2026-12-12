; KEYS.COM - prints AH:AL/flags (hex; flags = INT 16h AH=02h) of every key of INT 16h AH=0; ESC (01:1B) ends
        bits 16
        cpu 8086
        org 100h
.l:     xor ah, ah
        int 16h
        push ax
        mov al, ah
        call hex
        mov dl, ':'
        mov ah, 2
        int 21h
        pop ax
        push ax
        call hex
        mov dl, '/'
        mov ah, 2
        int 21h
        mov ah, 2
        int 16h
        call hex
        mov dl, ' '
        mov ah, 2
        int 21h
        pop ax
        cmp al, 1Bh
        jne .l
        ret
hex:    push ax
        mov cl, 4
        shr al, cl
        call nib
        pop ax
        and al, 0Fh
nib:    add al, '0'
        cmp al, '9'
        jbe .p
        add al, 7
.p:     mov dl, al
        mov ah, 2
        int 21h
        ret
