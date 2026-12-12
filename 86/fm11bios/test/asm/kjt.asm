; KJT.COM - Shift-JIS in the B800 screen (the I variant): INT 10h AH=0F3h turns it on, then kanji pairs written into B800 (or by the DOS console) are drawn.
; Page 1: pairs in colours, mixed with ASCII.  (a key)  Page 2: a row replaced by ASCII, a row shifted by one cell.  (a key)  Page 3: the DOS console writes
; Shift-JIS bytes.  (a key)
        bits 16
        cpu 8086
        org 100h
        mov dx, 0FDA0h
        mov al, 0Fh
        out dx, al
        mov ax, 0003h
        int 10h
        mov ax, 0F302h
        int 10h                 ; Shift-JIS on (loads the routine, clears the graphic screen)
        mov ax, 0B800h
        mov es, ax
        ; page 1: pairs in colours, mixed with ASCII
        mov di, 2 * 160 + 4
        mov si, line1
        mov bl, 07h
        call put
        mov di, 4 * 160 + 4
        mov si, line2
        mov bl, 0Ch
        call put
        mov di, 6 * 160 + 4
        mov si, line3
        mov bl, 0Ah
        call put
        mov di, 8 * 160 + 4
        mov si, line4
        mov bl, 0Eh
        call put
        mov di, 10 * 160 + 4
        mov si, line3
        mov bl, 09h
        call put
        call key
        ; page 2: row 4 -> ASCII, row 2 one cell to the right
        mov di, 4 * 160
        mov cx, 80
        mov ax, 0720h
        rep stosw
        mov di, 4 * 160 + 4
        mov si, t_plain
        mov bl, 07h
        call put
        mov di, 2 * 160
        mov cx, 80
        mov ax, 0720h
        rep stosw
        mov di, 2 * 160 + 6
        mov si, line1
        mov bl, 07h
        call put
        call key
        ; page 3: the DOS console
        mov ax, 0003h
        int 10h
        mov dx, msg
        mov ah, 9
        int 21h
        call key
        mov ax, 0F301h
        int 10h
        ret
key:    xor ah, ah
        int 16h
        ret
; ES:DI = the cell, SI = a zero terminated string, BL = the attribute
put:    lodsb
        or al, al
        jz .r
        mov ah, bl
        stosw
        jmp put
.r:     ret
line1:  db 93h, 0FAh, 96h, 7Bh, 8Ch, 0EAh, 82h, 0CCh, 95h, 5Ch, 8Eh, 0A6h, 83h, 65h, 83h, 58h, 83h, 67h, 0
line2:  db 'ABC ', 8Ah, 0BFh, 8Eh, 9Ah, 82h, 0A9h, 82h, 0E7h, ' DEF ', 8Eh, 9Ah, 8Ch, 60h, 82h, 0F0h, 93h, 0C7h, 82h, 0DDh, 0
line3:  db 82h, 0D0h, 82h, 0E7h, 82h, 0AAh, 82h, 0C8h, 81h, 40h, 83h, 4Ah, 83h, 5Eh, 83h, 4Ah, 83h, 69h, 0
line4:  db 'The kanji are drawn from the kanji ROM by the sub CPU.', 0
t_plain: db 'plain ASCII now (the kanji of this row are cleared)', 0
msg:    db 'DOS console: ', 93h, 0FAh, 96h, 7Bh, 8Ch, 0EAh, 82h, 0CCh, 95h, 5Ch, 8Eh, 0A6h, ' (INT 21h AH=9)', 13, 10, 'A>', '$'
