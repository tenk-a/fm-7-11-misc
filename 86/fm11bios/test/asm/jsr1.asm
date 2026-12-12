; JSR1.COM - E6: load a 6809 routine into the sub CPU RAM ($9400) with YAMAUCHI MOVE and call it with JSR twice, a PUT in between
        bits 16
        cpu 8086
        org 100h
SUBCTL  equ 0FD05h
SHRAM   equ 0FC80h
        mov ax, 0003h
        int 10h
        ; command A: MOVE the routine from the shared RAM ($9FA0) to $9400, then JSR $9400
        mov si, cmdA
        mov cx, cmdAlen
        mov di, code
        mov dx, codelen
        call tx
        ; a PUT in between (the ROM uses the sub CPU RAM): "PUT between" at row 12
        mov ah, 0F0h
        mov bx, put
        mov cx, putlen
        int 10h
        ; command B: JSR again (the counter must count on)
        mov si, cmdB
        mov cx, cmdBlen
        xor dx, dx
        call tx
        ; command C: JSR a third time after more PUTs
        mov ah, 0F0h
        mov bx, put2
        mov cx, put2len
        int 10h
        mov si, cmdB
        mov cx, cmdBlen
        xor dx, dx
        call tx
        ret

; send a TEST command: SI = command bytes (from +2), CX = length; DI = payload (to the shared RAM +20h), DX = payload length (0 = none)
tx:     push dx
        push cx
        push si
        push di
        call halt
        pop di
        pop si
        pop cx
        pop dx
        jc .e
        push cx
        mov cx, dx
        jcxz .nop
        mov bx, SHRAM + 20h
.pl:    mov al, [di]
        inc di
        push dx
        mov dx, bx
        out dx, al
        pop dx
        inc bx
        loop .pl
.nop:   pop cx
        mov dx, SHRAM
        xor al, al
        out dx, al
        inc dx
        out dx, al
        inc dx
.c:     lodsb
        out dx, al
        inc dx
        loop .c
        mov dx, SUBCTL
        xor al, al
        out dx, al
        mov bx, 60
.w:     xor cx, cx
.w2:    in al, dx
        test al, 80h
        jz .ok
        loop .w2
        dec bx
        jnz .w
.ok:    ret
.e:     mov dx, SUBCTL
        xor al, al
        out dx, al
        ret
halt:   mov bx, 60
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
        mov bx, 60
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
cmdA:   db 3Fh, 'YAMAUCHI'
        db 91h, 9Fh, 0A0h, 94h, 00h, 00h, codelen    ; MOVE $9FA0 -> $9400, length codelen
        db 93h, 94h, 00h                            ; JSR $9400
        db 90h
cmdAlen equ $ - cmdA
cmdB:   db 3Fh, 'YAMAUCHI'
        db 93h, 94h, 00h
        db 90h
cmdBlen equ $ - cmdB
code:   incbin "jsr1.bin"
codelen equ $ - code
put:    db 12h, 0, 12, 11h, 7, 'PUT between (row 12)'
putlen  equ $ - put
put2:   db 12h, 0, 14, 11h, 6, 'PUT again (row 14), then the 3rd JSR'
put2len equ $ - put2
