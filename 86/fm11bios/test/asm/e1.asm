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
        ; 2. halt the sub CPU, put the sentinel and the TEST command
        call halt
        jc  fail
        mov dx, SHRAM + 20h
        mov cx, 16
        mov al, 0AAh
.s:     out dx, al
        inc dx
        loop .s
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
        ; 3. wait for the sub CPU to become idle again (bit 7 = 0), time-out
        mov bx, 40
.w:     xor cx, cx
.w2:    mov dx, SUBCTL
        in al, dx
        test al, 80h
        jz .idle
        loop .w2
        dec bx
        jnz .w
        jmp short fail
.idle:  ; 4. halt, read back 16 bytes at FCA0, restore a harmless PUT-0 header
        call halt
        jc fail
        mov di, out
        mov dx, SHRAM + 20h
        mov cx, 16
.r:     in al, dx
        mov [di], al
        inc di
        inc dx
        loop .r
        mov dx, SHRAM
        mov al, 80h
        out dx, al
        mov dx, SHRAM + 2
        mov al, 3
        out dx, al
        inc dx
        xor al, al
        out dx, al
        mov dx, SUBCTL
        out dx, al
        ; 5. print the 16 bytes in hex
        mov si, out
        mov cx, 16
.p:     lodsb
        call hex
        mov dl, ' '
        mov ah, 2
        int 21h
        loop .p
        mov dx, crlf
        mov ah, 9
        int 21h
        ret
fail:   mov dx, failm
        mov ah, 9
        int 21h
        mov dx, SUBCTL
        xor al, al
        out dx, al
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
        db 91h, 80h, 00h, 9Fh, 0A0h, 00h, 10h   ; MOVE src=$8000 dst=$9FA0 len=16
        db 90h                          ; END
cmdlen  equ $ - cmd
crlf:   db 13, 10, '$'
failm:  db 'E1: time-out', 13, 10, '$'
out:    times 16 db 0
