; E37.COM - sub command $37 (user: "switches the PUT string command to Shift-JIS").  For P = 0..3 send $37 P (one parameter byte,
; format guessed), then PUT "P=n ABC <Shift-JIS kanji> DEF" at row n*2.  Compare the rows.
        bits 16
        cpu 8086
        org 100h
SUBCTL  equ 0FD05h
SHRAM   equ 0FC80h
        mov ah, 0F0h
        mov bx, clr
        mov cx, 1
        int 10h
        xor si, si                      ; P
nextp:  call halt
        jc  fail
        mov dx, SHRAM
        xor al, al
        out dx, al                      ; +0
        inc dx
        out dx, al                      ; +1
        inc dx
        mov al, 37h
        out dx, al                      ; +2 command
        inc dx
        mov ax, si
        out dx, al                      ; +3 parameter
        mov dx, SUBCTL
        xor al, al
        out dx, al                      ; run it
        call waitidle
        ; PUT the test line at row 2*P
        mov ax, si
        shl ax, 1
        mov [line + 2], al              ; SBA row
        mov ax, si
        add al, '0'
        mov [line + 6], al
        mov ah, 0F0h
        mov bx, line
        mov cx, linelen
        int 10h
        inc si
        cmp si, 4
        jb nextp
        ret
fail:   mov dx, failm
        mov ah, 9
        int 21h
        mov dx, SUBCTL
        xor al, al
        out dx, al
        ret
waitidle:
        mov bx, 40
.w:     xor cx, cx
.w2:    mov dx, SUBCTL
        in al, dx
        test al, 80h
        jz .ok
        loop .w2
        dec bx
        jnz .w
.ok:    ret
halt:   call waitidle
        mov dx, SUBCTL
        mov al, 80h
        out dx, al
        mov bx, 40
.c1:    xor cx, cx
.c2:    in al, dx
        test al, 80h
        jnz .ok
        loop .c2
        dec bx
        jnz .c1
        stc
        ret
.ok:    clc
        ret
clr:    db 0Ch
line:   db 12h, 0, 0, 11h, 7, 'P', '0', ' ', 'ABC '
        db 8Ah, 0BFh, 8Eh, 9Ah         ; Shift-JIS "kanji" (2 characters)
        db 82h, 0A0h, 82h, 0A2h        ; Shift-JIS hiragana a i
        db 0B1h, 0B2h                  ; half-width katakana
        db ' DEF'
linelen equ $ - line
failm:  db 'E37: time-out', 13, 10, '$'
