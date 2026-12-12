; FM256.COM - all 256 character codes of the FM-11 ANK font (E9): a 16x16 grid in the sub CPU text VRAM (the row = the high nibble, one blank cell between the
; characters), written with TEST/MOVE straight to $8000 (no code conversion).
        bits 16
        cpu 8086
        org 100h
SUBCTL  equ 0FD05h
SHRAM   equ 0FC80h
        mov dx, 0FDA0h
        mov al, 0Fh
        out dx, al
        mov ax, 0003h
        int 10h
        mov bl, 8               ; BL = the high nibble 8..15 (80h-FFh), two text rows each; row 1 = the column numbers
.row:   mov di, buf
        mov al, bl
        mov cl, 4
        shl al, cl
        mov ah, 16
.c:     mov [di], al
        mov byte [di + 1], 7
        mov word [di + 2], 0720h
        mov word [di + 4], 0720h
        add di, 6
        inc al
        dec ah
        jnz .c
        mov al, bl
        sub al, 8
        shl al, 1
        xor ah, ah
        add ax, 3
        mov cx, 80
        mul cx
        add ax, 6
        shl ax, 1
        add ax, 8000h
        mov bp, ax
        mov di, buf
        mov dx, 96
        push bx
        call movecmd
        pop bx
        inc bl
        cmp bl, 16
        jb .row
        ; the column numbers 0-F in row 1, the row numbers 8-F in column 2
        mov di, buf
        xor al, al
.h:     mov bl, al
        add bl, '0'
        cmp bl, '9'
        jbe .d
        add bl, 7
.d:     mov [di], bl
        mov byte [di + 1], 6
        mov word [di + 2], 0720h
        mov word [di + 4], 0720h
        add di, 6
        inc al
        cmp al, 16
        jb .h
        mov bp, 8000h + 2 * (80 + 6)
        mov di, buf
        mov dx, 96
        call movecmd
        mov ah, 02h
        xor bh, bh
        mov dx, 1400h
        int 10h
        ret

; --- sub CPU transfers ---
; MOVE the DX bytes at DI to the sub address BP
movecmd:
        mov ax, bp
        mov [cmdm + 12], ah
        mov [cmdm + 13], al
        mov byte [cmdm + 14], 0
        mov [cmdm + 15], dl
        mov si, cmdm
        mov cx, 17
        jmp tx
; send a TEST command: SI = command bytes (from +2), CX = length; DI = payload (to the shared RAM +20h), DX = payload length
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

cmdm:   db 3Fh, 'YAMAUCHI', 91h, 9Fh, 0A0h, 0, 0, 0, 0, 90h
buf:    times 100 db 0
