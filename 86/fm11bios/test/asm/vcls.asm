; VCLS.COM - 20 times: 24 lines of text (ASCII + Shift-JIS) through DOS, a fixed delay, a clear screen (INT 10h AH=06h AL=0, AH=02h home), a
; fixed delay.  "VCLS K" leaves the text of the last round and waits for a key
        bits 16
        cpu 8086
        org 100h
        mov word [cnt], 20
.l:     call cls
        mov bp, 24
.t:     mov ax, bp
        add al, 'A'
        mov [line], al
        mov dx, line
        mov ah, 9
        int 21h
        dec bp
        jnz .t
        call delay
        dec word [cnt]
        jz .e
        call cls
        call delay
        jmp .l
.e:     cmp byte [82h], 'K'
        jne .x
        xor ax, ax
        int 16h
.x:     ret
cls:    mov ax, 0600h
        mov bh, 07h
        xor cx, cx
        mov dx, 184Fh
        int 10h
        mov ah, 02h
        xor bh, bh
        xor dx, dx
        int 10h
        ret
delay:  mov cx, 30000
.d:     loop .d
        ret
cnt:    dw 0
line:   db 'A clear screen ', 89h, 0E6h, 96h, 0CAh, 8Fh, 0C1h, 8Bh, 8Eh, ' 0123456789 ', 93h, 0FAh, 96h, 7Bh, 8Ch, 0EAh, ' abcdefghijklmnopqrstuvwxyz ', 0B6h, 0C0h, 0B6h, 0C5h, 13, 10, '$'
