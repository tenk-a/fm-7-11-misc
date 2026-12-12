; VT.COM - the IBM text VRAM variant: direct writes to B800, INT 10h functions
        bits 16
        cpu 8086
        org 100h
        mov ax, 0003h
        int 10h                         ; set mode 3: clears the screen
        ; direct B800 writes: row 1 text, row 2 colours on black, row 3 backgrounds
        mov ax, 0B800h
        mov es, ax
        mov di, 160 * 1
        mov si, t1
        mov ah, 07h
.t1:    lodsb
        or al, al
        jz .t1e
        stosw
        jmp .t1
.t1e:   mov di, 160 * 2
        mov cx, 16
        mov al, 'X'
        mov ah, 0
.fg:    mov [es:di], al
        mov [es:di+1], ah
        add di, 2
        inc ah
        loop .fg
        mov di, 160 * 3
        mov cx, 8
        mov al, 'Y'
        mov ah, 07h
.bg:    mov [es:di], al
        mov [es:di+1], ah
        add di, 2
        add ah, 10h
        loop .bg
        ; INT 10h AH=09: 10 chars attr 1Eh (yellow on blue) at (row 5, col 4); AH=02 first
        mov ah, 02h
        xor bh, bh
        mov dh, 5
        mov dl, 4
        int 10h
        mov ax, 0941h
        mov bx, 001Eh
        mov cx, 10
        int 10h
        ; AH=13h string with cursor update at (7, 10), attribute 0Fh
        mov ax, 1301h
        mov bx, 000Fh
        mov cx, s2len
        mov dx, 070Ah
        push cs
        pop es
        mov bp, s2
        int 10h
        ; AH=06 scroll up 2 lines in the window rows 9-12 cols 10-40 (fill attr 70h): put text there first
        mov ax, 0B800h
        mov es, ax
        mov di, 160 * 9 + 20
        mov cx, 4
.w:     push cx
        push di
        mov cx, 31
        mov ax, 0720h
        rep stosw
        pop di
        pop cx
        mov byte [es:di], 'a'
        add di, 160
        loop .w
        mov ax, 0602h
        mov bh, 70h
        mov cx, 090Ah
        mov dx, 0C28h
        int 10h
        ; AH=08: read the character at (1,0) and write it at row 14 col 0 by teletype
        mov ah, 02h
        xor bh, bh
        mov dx, 0100h
        int 10h
        mov ah, 08h
        int 10h
        mov [ch1], al
        mov ah, 02h
        mov dx, 0E00h
        int 10h
        mov al, [ch1]
        mov ah, 0Eh
        int 10h
        mov al, '<'
        int 10h
        ; leave the cursor at row 20 (the prompt appears there), wait about 4 s on the tick, then return
        mov ah, 02h
        mov dx, 1400h
        int 10h
        xor ah, ah
        int 1Ah
        mov bx, dx
        add bx, 80
.wt:    xor ah, ah
        int 1Ah
        cmp dx, bx
        jb .wt
        ret
t1:     db 'Direct B800 write: row 1. Row 2 = 16 attributes 00..0F, row 3 = 8 backgrounds', 0
s2:     db 'INT 10h AH=13h string at (7,10)'
s2len   equ $ - s2
ch1:    db 0
