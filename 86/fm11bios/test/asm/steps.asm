; STEPS - INT 3 for the shim of -DSTEPS: shows the letter behind the INT 3 (a capital one: and the byte at the word behind it)

        bits    16
        cpu     8086
        org     2D00h                   ; the shim calls this at the init: the handler goes to 0000:0A00 (ES = 0, DS = CS)

        push    si
        push    di
        push    cx
        mov     si, hnd
        mov     di, 0A00h
        mov     cx, hend - hnd
        cld
        rep     movsb
        mov     word [es:0Ch], 0A00h
        mov     word [es:0Eh], 0
        pop     cx
        pop     di
        pop     si
        ret

hnd:    push    bp
        mov     bp, sp
        push    ax
        push    bx
        push    cx
        push    dx
        push    si
        push    ds
        lds     si, [bp + 2]
        cld
        lodsb
        call    out1
        cmp     al, 'Z'
        ja      .e
        lodsw
        xchg    bx, ax
        mov     al, [bx]
        push    ax
        mov     cl, 4
        shr     al, cl
        call    hex1
        pop     ax
        call    hex1
.e:     mov     [bp + 2], si
        pop     ds
        pop     si
        pop     dx
        pop     cx
        pop     bx
        pop     ax
        pop     bp
        iret
hex1:   and     al, 15
        add     al, 90h
        daa
        adc     al, 40h
        daa
out1:   mov     ah, al                  ; the PUT command of the sub CPU
        mov     dx, 0FD05h
.w:     in      al, dx
        shl     al, 1
        jc      .w
        mov     al, 82h
        out     dx, al
.h:     in      al, dx
        shl     al, 1
        jnc     .h
        mov     dx, 0FC80h
        xor     al, al
        out     dx, al
        inc     dx
        out     dx, al
        inc     dx
        mov     al, 3
        out     dx, al
        inc     dx
        mov     al, 1
        out     dx, al
        inc     dx
        mov     al, ah
        out     dx, al
        mov     dx, 0FD05h
        mov     al, 2
        out     dx, al
        xor     cx, cx                  ; about 0.14 s
.l:     loop    .l
        mov     al, ah
%ifdef STOP
        cmp     al, STOP                ; a test of the display: stop at this letter
        je      $
%endif
        ret
hend:
        times   256 - ($ - $$) db 0
