; DBT.COM - the DBCS lead byte table of the DOS (INT 21h AH=63h): prints "N: 81-9F E0-FC" in hex, and the DOS version
        bits 16
        cpu 8086
        org 100h
        mov dx, m0
        mov ah, 9
        int 21h
        mov ax, 6300h
        int 21h                 ; DS:SI -> the table
        mov ah, 0
        jc .e
        mov di, buf
        mov cx, 12
.c:     lodsb
        call hex
        mov al, ' '
        stosb
        loop .c
        mov al, '$'
        stosb
        push cs
        pop ds
        mov dx, msg
        mov ah, 9
        int 21h
        mov dx, buf
        mov ah, 9
        int 21h
        ret
.e:     push cs
        pop ds
        mov dx, msg_e
        mov ah, 9
        int 21h
        ret
hex:    push cx
        push ax
        mov cl, 4
        shr al, cl
        call nib
        pop ax
        pop cx
        and al, 0Fh
nib:    add al, '0'
        cmp al, '9'
        jbe .s
        add al, 7
.s:     stosb
        ret
m0:     db 'start', 13, 10, '$'
msg:    db 'DBCS table (AH=63h): $'
msg_e:  db 'AH=63h failed$'
buf:    times 80 db 0
