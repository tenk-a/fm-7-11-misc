; FMHDINIT - the init: finds the hard disks and gives them the INT 13h units 80h-83h (h_tab, h_n of fmhdd.asm).  Not resident:
; s_boot reads it behind the 6809 routine into CFGBUF.  The boot drive (or the drive 0) comes first, then the others in their order.
; The byte before the 55AAh of the DOS boot sector is the number of the hard disks that the DOS can use: 4 (edrboot.asm), 0 = 2 (IO.SYS)

hd_init:
        mov     al, [h_tab + 2]         ; the first drive
        and     al, 1
        shl     al, 1
        or      al, [h_tab + 3]
        mov     bh, al
        mov     bl, al
        mov     di, h_tab
        mov     word [di], 0
        call    .d
        mov     byte [hd_tmo], 1
        mov     bl, 0
.n:     cmp     bl, bh
        je      .s
        call    .d
.s:     inc     bx
        cmp     bl, 4
        jb      .n
        mov     byte [hd_tmo], 16
        ret

; the drive BL: the next unit, its entry at DI
.d:     mov     al, 2
        cmp     byte [es:7E00h + 1FDh], 4       ; (ES = 0)
        jne     .l
        mov     al, 4
.l:     cmp     [h_n], al
        jae     .x
        mov     al, bl
        and     al, 1
        mov     [h_p], al
        or      al, 70h
        mov     [h_m], al
        mov     al, bl
        shr     al, 1
        or      al, 20h
        mov     [h_sel], al
        mov     dx, MDCS
        out     dx, al
        mov     dl, MDCC & 255
        in      al, dx
        shl     al, 1                   ; the MDC of the pair is ready?
        jnc     .x
        call    hd_mode
        jc      .x
        mov     al, 14h                 ; the type of the drive
        mov     si, h_p
        mov     cx, 2
        call    hd_cmd
        jc      .x
        mov     al, [h_r + 4]
        mov     si, h_typ - 3
.t:     add     si, 3
        cmp     byte [si], 0
        je      .x
        cmp     al, [si]
        jne     .t
        mov     ax, [si + 1]
        mov     [di], ax
        mov     al, [h_sel]
        mov     ah, [h_p]
        mov     [di + 2], ax
        add     di, 4
        inc     byte [h_n]
.x:     ret

; the type of the drive (the command 14h), its cylinders of 4 x 32 x 512 bytes (64KB)
h_typ:  db      04h                     ; M2231B  157 x 4 x 32 x 256
        dw      78
        db      08h                     ; M2230B  315 x 2
        dw      78
        db      05h                     ; M2232B  157 x 6
        dw      117
        db      09h                     ; M2233B  315 x 4
        dw      157
        db      0Ah                     ; M2234B  315 x 6
        dw      236
        db      0Ch                     ; M2235B  315 x 8
        dw      315
        db      14h                     ; M2241B  747 x 4
        dw      373
        db      15h                     ; M2242B  747 x 7
        dw      653
        db      16h                     ; M2243B  747 x 11
        dw      1024
        db      0
