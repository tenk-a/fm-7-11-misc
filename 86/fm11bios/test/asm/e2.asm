; E1.COM - does the sub CPU accept the TEST ("YAMAUCHI") command?  PUT "HELLO", then MOVE the text VRAM start
; ($8000, 16 bytes) into the shared RAM ($9FA0 = main FCA0) and read it back.  Sentinel AAh is written first.
        bits 16
        cpu 8086
        org 100h
SUBCTL  equ 0FD05h
SHRAM   equ 0FC80h
        ; 1. PUT: locate (0,0), attribute 7, "HELLO"
        mov ah, 0F0h
        mov bx, put
        mov cx, putlen
        int 10h
        ; 2. halt, build the payload at FCA0 (80 bytes), the TEST command with one MOVE to row 5
        call halt
        jc  fail
        mov dx, SHRAM + 20h
        mov cx, 40
        mov al, 'A'
        mov bl, 1
.pl:    out dx, al
        inc dx
        push ax
        mov al, bl
        out dx, al
        inc dx
        pop ax
        inc al
        inc bl
        cmp bl, 7
        jbe .ok1
        mov bl, 1
.ok1:   loop .pl
        mov dx, SHRAM
        mov si, cmd
        mov cx, cmdlen
.c:     lodsb
        out dx, al
        inc dx
        loop .c
        mov dx, SUBCTL
        xor al, al
        out dx, al                      ; release: the sub CPU runs the command
        ret
fail:   mov dx, failm
        mov ah, 9
        int 21h
        ret
; halt the sub CPU (wait until idle, ask for halt, wait until halted): CF = time-out
halt:   mov bx, 40
.a:     xor cx, cx
.b:     mov dx, SUBCTL
        in al, dx
        test al, 80h
        jz .go
        loop .b
        dec bx
        jnz .a
        stc
        ret
.go:    mov al, 80h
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
hex:    push cx
        push ax
        mov cl, 4
        shr al, cl
        call nib
        pop ax
        and al, 0Fh
        call nib
        pop cx
        ret
nib:    add al, '0'
        cmp al, '9'
        jbe .o
        add al, 7
.o:     mov dl, al
        mov ah, 2
        int 21h
        ret
put:    db 0Ch, 12h, 0, 0, 11h, 7, 'HELLO'
putlen  equ $ - put
cmd:    db 0, 0, 3Fh
        db 'YAMAUCH'                    ; 8 bytes of padding (FM-7 and later ignore the contents)
        db 'I'
        db 91h, 9Fh, 0A0h, 83h, 20h, 00h, 50h   ; MOVE src=$9FA0 dst=$8320 (row 5) len=80
        db 90h                          ; END
cmdlen  equ $ - cmd
crlf:   db 13, 10, '$'
failm:  db 'E1: time-out', 13, 10, '$'
out:    times 16 db 0
