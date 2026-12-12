; KJM.COM - the text modes: page 1 mode 1 (CP437), page 2 mode 0 (FM font codes), page 3 mode 2 (AX).  Every page: a box with single/double lines,
; blocks, suits, accented letters, kana (A1h-DFh) and a Shift-JIS line, written straight into B800.
        bits 16
        cpu 8086
        org 100h
        mov dx, 0FDA0h
        mov al, 0Fh
        out dx, al
        mov byte [pg], 0
.page:  mov bl, [pg]
        xor bh, bh
        mov bl, [modes + bx]
        mov al, bl
        mov ah, 0F3h
        int 10h
        mov ax, 0003h
        int 10h
        mov ax, 0B800h
        mov es, ax
        mov di, 160 * 1 + 4
        mov si, t_title
        call put
        mov al, bl
        add al, '0'
        stosb
        mov di, 160 * 3 + 4
        mov si, t_box
        call putl
        mov si, t_misc
        mov di, 160 * 12 + 4
        call put
        mov si, t_kana
        mov di, 160 * 14 + 4
        call put
        mov si, t_sj
        mov di, 160 * 16 + 4
        call put
        xor ah, ah
        int 16h
        inc byte [pg]
        cmp byte [pg], 4
        jb .page
        mov ax, 0F301h
        int 10h
        ret
put:    lodsb
        or al, al
        jz .r
        mov ah, 07h
        stosw
        jmp put
.r:     ret
; the box lines: 7 strings, each at a row below the last
putl:   mov cx, 8
.l:     push cx
        push di
        call put
        pop di
        add di, 160
        pop cx
        loop .l
        ret
modes:  db 3, 1, 2, 0
pg:     db 0
t_title: db 'Text mode ', 0
t_box:  db 0DAh, 0C4h, 0C4h, 0C4h, 0C2h, 0C4h, 0C4h, 0C4h, 0BFh, '  ', 0C9h, 0CDh, 0CDh, 0CDh, 0CBh, 0CDh, 0CDh, 0CDh, 0BBh, '  ', 0B0h, 0B1h, 0B2h, 0DBh, 0DCh, 0DFh, 0DDh, 0DEh, 0
        db 0B3h, ' A ', 0B3h, ' B ', 0B3h, '  ', 0BAh, ' A ', 0BAh, ' B ', 0BAh, 0
        db 0C3h, 0C4h, 0C4h, 0C4h, 0C5h, 0C4h, 0C4h, 0C4h, 0B4h, '  ', 0CCh, 0CDh, 0CDh, 0CDh, 0CEh, 0CDh, 0CDh, 0CDh, 0B9h, 0
        db 0B3h, ' C ', 0B3h, ' D ', 0B3h, '  ', 0BAh, ' C ', 0BAh, ' D ', 0BAh, 0
        db 0C0h, 0C4h, 0C4h, 0C4h, 0C1h, 0C4h, 0C4h, 0C4h, 0D9h, '  ', 0C8h, 0CDh, 0CDh, 0CDh, 0CAh, 0CDh, 0CDh, 0CDh, 0BCh, 0
        db 0D5h, 0CDh, 0B8h, ' ', 0C6h, 0CDh, 0B5h, ' ', 0D8h, ' ', 0D6h, 0C4h, 0B7h, ' ', 0C7h, 0C4h, 0B6h, ' ', 0D7h, 0
        db 'path C:\DOS\FORMAT.COM  ~ | ', 0
        db 0
t_misc: db 'suits ', 3, 4, 5, 6, ' arrows ', 24, 25, 26, 27, ' accents ', 82h, 0A0h, 85h, 81h, 84h, 94h, ' sym ', 0F1h, 0F8h, 0FBh, 0
t_kana: db 'half-width kana A1h-DFh: ', 0B1h, 0B2h, 0B3h, 0B4h, 0B5h, 0A6h, 0DDh, 0D7h, 0
t_sj:   db 93h, 0FAh, 96h, 7Bh, 8Ch, 0EAh, ' Shift-JIS ', 82h, 0D0h, 82h, 0E7h, 82h, 0AAh, 82h, 0C8h, 0
