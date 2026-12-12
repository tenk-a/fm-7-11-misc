; MAKEF.COM - creates files with Shift-JIS names (a trail byte 5Ch among them) and a text line in each: tests the DBCS handling of the DOS and COMMAND.COM
        bits 16
        cpu 8086
        org 100h
        mov si, names
        mov byte [mode], 0
        cmp byte [80h], 2
        jb .n
        cmp byte [82h], 'd'
        jne .n
        mov byte [mode], 1
.n:     cmp byte [si], 0
        je .done
        mov dx, si
        cmp byte [mode], 0
        jne .del
        xor cx, cx
        mov ah, 3Ch
        int 21h
        jc .fail
        mov bx, ax
        push dx
        mov dl, '+'
        mov ah, 2
        int 21h
        pop dx
        mov dx, text
        mov cx, textlen
        mov ah, 40h
        int 21h
        mov ah, 3Eh
        int 21h
.s:     lodsb
        or al, al
        jnz .s
        jmp .n
.del:   mov ah, 41h
        int 21h
        jc .fail
        mov dl, '-'
        mov ah, 2
        int 21h
        jmp .s
.done:  mov dx, m_ok
        mov ah, 9
        int 21h
        ret
.fail:  mov bl, al
        mov al, bl
        add al, '0'
        cmp al, '9'
        jbe .d
        add al, 7
.d:     mov dl, '!'
        mov ah, 2
        int 21h
        mov dl, al
        mov ah, 2
        int 21h
        mov dl, ' '
        mov ah, 2
        int 21h
        jmp .s
names:  db 95h, 5Ch, '.TXT', 0          ; hyou: the trail byte is 5Ch (a backslash)
        db 83h, 5Ch, 83h, 5Ch, '.TXT', 0 ; so so
        db 'A.TXT', 0
        db 0
mode:   db 0
text:   db 'file with a Shift-JIS name', 13, 10
textlen equ $ - text
m_ok:   db 'files made', 13, 10, '$'
m_f:    db 'create failed', 13, 10, '$'
