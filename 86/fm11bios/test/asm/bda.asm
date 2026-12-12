; BDA.COM - print BIOS data area fields: 40:10, 40:13, 40:49, 40:4A, 40:63, 40:84, then 40:6C before and after ~1 s
        bits 16
        cpu 8086
        org 100h
        mov ax, 40h
        mov es, ax
        mov bx, 10h
        call w
        mov bx, 13h
        call w
        mov bx, 49h
        call w
        mov bx, 4Ah
        call w
        mov bx, 63h
        call w
        mov bx, 84h
        call w
        mov bx, 6Ch
        call w
        mov dx, [es:6Ch]
        mov cx, dx
.l:     mov dx, [es:6Ch]
        sub dx, cx
        cmp dx, 20
        jb .l
        mov bx, 6Ch
        call w
        ret
w:      mov ax, [es:bx]
        push ax
        mov al, bl
        call hb
        mov dl, '='
        mov ah, 2
        int 21h
        pop ax
        push ax
        mov al, ah
        call hb
        pop ax
        call hb
        mov dl, ' '
        mov ah, 2
        int 21h
        ret
hb:     push ax
        mov cl, 4
        shr al, cl
        call nb
        pop ax
        and al, 0Fh
nb:     add al, '0'
        cmp al, '9'
        jbe .o
        add al, 7
.o:     mov dl, al
        mov ah, 2
        int 21h
        ret
