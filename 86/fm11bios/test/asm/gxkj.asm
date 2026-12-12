; GXKJ.COM - Shift-JIS cells straight into the text VRAM (INT 10h AH=0FEh): kanji in colours, the half-width kana, a lead byte at column 79
        bits 16
        cpu 8086
        org 100h
        mov     ax, 0B800h
        mov     es, ax
        xor     di, di
        mov     ah, 0FEh
        int     10h
        mov     di, 2 * 160
        mov     si, kj
        mov     bl, 07h
.k:     lodsw
        or      ax, ax
        jz      .kd
        mov     dl, ah
        mov     ah, bl
        stosw
        mov     al, dl
        stosw
        add     bl, 11h
        and     bl, 7Fh
        jmp     .k
.kd:    mov     di, 4 * 160
        mov     al, 0A1h
        mov     ah, 07h
.h:     stosw
        inc     al
        cmp     al, 0E0h
        jb      .h
        mov     di, 5 * 160
        mov     si, asc
        mov     ah, 1Eh
.a:     lodsb
        or      al, al
        jz      .ad
        stosw
        jmp     .a
.ad:    mov     di, 6 * 160 + 79 * 2
        mov     ax, 0788h
        stosw
        mov     ax, 0778h
        stosw
        mov     dx, 0800h
        mov     ah, 2
        xor     bh, bh
        int     10h
        mov     ax, 4C00h
        int     21h
kj:     db      8Ah, 0BFh, 8Eh, 9Ah, 82h, 0A0h, 83h, 65h, 83h, 58h, 83h, 67h, 81h, 40h, 93h, 0FAh, 96h, 7Bh, 8Ch, 0EAh, 0, 0
asc:    db      'ASCII \ ~ [', 5Ch, '] yen and overline', 0
