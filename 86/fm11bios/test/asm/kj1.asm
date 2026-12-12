; KJ1.COM - show the kanji ROM patterns: 1000 consecutive patterns per screen, a key shows the next 1000.
        bits 16
        cpu 8086
        org 100h
SUBCTL  equ 0FD05h
SHRAM   equ 0FC80h
        mov dx, 0FDA0h
        mov al, 0Fh
        out dx, al              ; text and graphic display on
        mov ax, 0003h
        int 10h                 ; the text screen blank
        ; the first pattern number: the decimal number in the command line (default 0)
        xor ax, ax
        mov si, 81h
        mov bl, [80h]
        xor bh, bh
        mov cx, bx
.dg:    jcxz .dd
        mov bl, [si]
        inc si
        sub bl, '0'
        cmp bl, 9
        ja .skip
        mov dx, 10
        mul dx
        xor bh, bh
        add ax, bx
.skip:  dec cx
        jmp .dg
.dd:    mov [idx], ax
        mov byte [first], 1
.page:  mov ax, [idx]
        mov [params], al        ; hi/lo for the sub CPU (big endian)
        xchg al, ah
        mov [params], al
        mov al, ah
        xchg al, ah
        mov ax, [idx]
        mov [params + 1], al
        mov [params], ah
        cmp byte [first], 0
        je .again
        mov byte [first], 0
        mov si, cmdA
        mov cx, cmdAlen
        mov di, payloadA
        mov dx, payloadAlen
        call tx
        jmp short .wait
.again: mov si, cmdB
        mov cx, cmdBlen
        mov di, params
        mov dx, 2
        call tx
.wait:  xor ah, ah
        int 16h                 ; a key: the next page
        add word [idx], 1000
        cmp word [idx], 4096
        jb .page
        ret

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
; command A: MOVE the parameters ($9FA0 -> $9600, 2 bytes) and the code ($9FA2 -> $9400), JSR
cmdA:   db 3Fh, 'YAMAUCHI'
        db 91h, 9Fh, 0A0h, 96h, 00h, 00h, 02h
        db 91h, 9Fh, 0A2h, 94h, 00h, 00h, codelen
        db 93h, 94h, 00h
        db 90h
cmdAlen equ $ - cmdA
; command B: only the new parameters, JSR
cmdB:   db 3Fh, 'YAMAUCHI'
        db 91h, 9Fh, 0A0h, 96h, 00h, 00h, 02h
        db 93h, 94h, 00h
        db 90h
cmdBlen equ $ - cmdB
payloadA:
params: db 0, 0                        ; the first command takes them from here too
code:   incbin "kj1.bin"
codelen equ $ - code
payloadAlen equ $ - payloadA
idx:    dw 0
first:  db 1
