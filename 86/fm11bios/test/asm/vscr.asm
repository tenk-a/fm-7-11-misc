; VSCR.COM - editor-like window scrolls: "VSCR n", n = 1 up full width, 2 down full width, 3 up left half, 4 down left half; 60 times: INT 10h
; AH=06h/07h by one line in the rows 1-22, a new line (ASCII + Shift-JIS) straight into the text VRAM, a fixed delay.  "VSCR nK" waits for a key at the end
        bits 16
        cpu 8086
        org 100h
        mov al, [82h]
        sub al, '1'
        mov [kind], al
        mov ax, 0B800h
        mov es, ax
        xor di, di
        mov ah, 0FEh
        int 10h
        mov ax, 0600h
        mov bh, 07h
        xor cx, cx
        mov dx, 184Fh
        int 10h
        mov word [cnt], 60
.l:     mov ah, 06h
        test byte [kind], 1
        jz .u
        mov ah, 07h
.u:     mov al, 1
        mov bh, 07h
        mov cx, 0100h
        mov dx, 164Fh
        test byte [kind], 2
        jz .f
        mov dl, 39
.f:     int 10h
        mov di, 22 * 160
        test byte [kind], 1
        jz .b
        mov di, 1 * 160
.b:     mov ax, [cnt]
        mov bl, 10
        div bl
        add ax, '00'
        mov [line + 5], ax
        mov si, line
        mov cx, linelen
        test byte [kind], 2
        jz .w
        mov cx, 40
.w:     mov ah, [cnt]
        and ah, 7
        jnz .c
        mov ah, 7
.c:     lodsb
        stosw
        loop .c
        mov cx, 30000
.d:     loop .d
        dec word [cnt]
        jnz .l
        mov ah, 02h
        xor bh, bh
        mov dx, 1700h
        int 10h
        cmp byte [83h], 'K'
        jne .x
        xor ax, ax
        int 16h
.x:     ret
kind:   db 0
cnt:    dw 0
line:   db 'Line 00: ', 8Ah, 0BFh, 8Eh, 9Ah, 83h, 65h, 83h, 58h, 83h, 67h, ' window scroll ', 93h, 0FAh, 96h, 7Bh, 8Ah, 0BFh
        db 8Ch, 0EAh, 82h, 0CCh, 95h, 5Ch, 8Eh, 0A6h, ' ', 0B6h, 0C0h, 0B6h, 0C5h, ' abcdefghijklmnopqrstuvwxyz 0123'
linelen equ $ - line
