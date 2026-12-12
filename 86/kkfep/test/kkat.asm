; kkat.asm: KKAT.COM - types keys through INT 16h AH=05h, dumps the cursor row and the result
        bits    16
        cpu     8086
        org     100h

        mov     si, 81h
.sk:    lodsb
        cmp     al, ' '
        je      .sk
        dec     si
        mov     di, keys
.cp:    lodsb
        cmp     al, 0Dh
        je      .ce
        cmp     al, '_'
        jne     .c1
        mov     al, ' '
.c1:    stosb
        jmp     short .cp
.ce:    mov     byte [di], 0
        mov     si, keys
        call    stuff
        mov     di, obuf
        call    drain
        mov     al, '|'
        stosb
        push    di
        mov     ah, 3
        xor     bh, bh
        int     10h
        mov     al, dh
        mov     bl, 80
        mul     bl
        shl     ax, 1
        push    ax
        xor     di, di
        mov     ax, 0B800h
        mov     es, ax
        mov     ah, 0FEh
        int     10h
        pop     si
        add     si, di
        pop     di
        push    ds
        push    es
        pop     ds
        pop     es
        mov     cx, 80
.row:   lodsw
        stosb
        loop    .row
        push    es
        pop     ds
        mov     al, '|'
        stosb
        mov     si, enter
        call    stuff
        call    drain
        mov     ax, 0A0Dh
        stosw
        mov     [oend], di
        mov     dx, fname
        xor     cx, cx
        mov     ah, 3Ch
        int     21h
        jc      .x
        mov     bx, ax
        mov     dx, obuf
        mov     cx, [oend]
        sub     cx, dx
        mov     ah, 40h
        int     21h
        mov     ah, 3Eh
        int     21h
.x:     mov     ax, 4C00h
        int     21h

stuff:  lodsb
        or      al, al
        jz      .r
        mov     cl, al
        xor     ch, ch
        cmp     al, 0Dh
        jne     .p
        mov     ch, 1Ch
.p:     mov     ah, 5
        int     16h
        jmp     short stuff
.r:     ret

drain:  mov     ah, 1
        int     16h
        jz      .r
        xor     ah, ah
        int     16h
        stosb
        jmp     short drain
.r:     ret

fname:  db      'KKAT.TXT', 0
enter:  db      0Dh, 0
oend:   dw      0
keys:   times 32 db 0
obuf:
