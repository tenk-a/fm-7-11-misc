; GXTEST.COM - rows 1-8: the 256 CP437 characters (32 a row, white); rows 10-17: 'Ab' in the 16 foregrounds (columns) on the 8 backgrounds (rows)
        bits 16
        cpu 8086
        org 100h
        mov     ax, 3
        int     10h
        xor     bl, bl
.c:     mov     al, bl
        mov     cl, 5
        shr     al, cl
        inc     al
        mov     dh, al
        mov     al, bl
        and     al, 31
        shl     al, 1
        mov     dl, al
        mov     ah, 2
        xor     bh, bh
        int     10h
        mov     al, bl
        push    bx
        mov     bl, 07h
        mov     cx, 1
        mov     ah, 9
        int     10h
        pop     bx
        inc     bl
        jnz     .c
        xor     bl, bl
.a:     mov     al, bl
        mov     cl, 4
        shr     al, cl
        add     al, 10
        mov     dh, al
        mov     al, bl
        and     al, 15
        mov     cl, 2
        shl     al, cl
        mov     dl, al
        mov     ah, 2
        xor     bh, bh
        int     10h
        push    bx
        mov     al, 'A'
        mov     cx, 1
        mov     ah, 9
        int     10h
        inc     dl
        mov     ah, 2
        int     10h
        mov     al, 'b'
        mov     ah, 9
        int     10h
        pop     bx
        inc     bl
        cmp     bl, 80h
        jb      .a
        mov     dx, 1200h
        mov     ah, 2
        xor     bh, bh
        int     10h
        mov     ax, 4C00h
        int     21h
