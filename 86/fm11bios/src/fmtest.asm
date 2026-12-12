; FMTEST - debug boot sector: INT 13h read of the root, prints AH
        bits    16
        cpu     8086
        org     7C00h
        jmp     short s
        nop
        times   3Eh - ($ - $$) db 0
s:      cli
        xor     ax, ax
        mov     ss, ax
        mov     sp, 7C00h
        mov     es, ax
        mov     ds, ax
        sti
        mov     al, 'T'
        call    pr
        xor     ax, ax
        int     13h
        mov     al, 'a'
        call    pr
        mov     ax, 0201h               ; read 1 sector
        mov     bx, 500h
        mov     cx, 4                   ; cylinder 0, sector 4
        mov     dx, 100h                ; head 1, drive 0
        int     13h
        mov     al, 'b'
        call    pr
        mov     al, ah
        call    hex8
        mov     bx, 500h
        mov     cx, 8
.l:     mov     al, [bx]
        inc     bx
        call    pr
        loop    .l
h:      hlt
        jmp     h
hex8:   push    ax
        mov     cl, 4
        shr     al, cl
        call    nib
        pop     ax
        and     al, 0Fh
nib:    add     al, '0'
        cmp     al, '9'
        jbe     pr
        add     al, 7
pr:     push    ax
        push    bx
        push    cx
        mov     ah, 0Eh
        mov     bx, 7
        int     10h
        pop     cx
        pop     bx
        pop     ax
        ret
        times   1FEh - ($ - $$) db 0
        dw      0AA55h
