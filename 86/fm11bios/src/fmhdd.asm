; FMHDD - INT 13h units 80h-83h of the shim: the FM-11 hard disks (MDC) as 4 heads x 32 sectors of 512 bytes; fmhdinit.asm finds them

MDCC    equ     0FDC0h                  ; command / status
MDCS    equ     0FDC2h                  ; select

; rw: DL is not a floppy.  CX, DH = cylinder / sector, head; [v_cnt] sectors <-> [v_es]:[v_bx]
hd_drv: call    hd_unit
        xchg    ax, di
        mov     bl, ch
        mov     bh, cl
        mov     al, cl
        mov     cl, 6
        shr     bh, cl                  ; BX = the cylinder
        cmp     bx, di                  ; (0: no hard disk)
        jae     .ns
        cmp     dh, 4
        jae     .ns
        and     al, 3Fh
        dec     ax
        cmp     al, 32
        jb      .k
.ns:    jmp     rw.nsec
.k:     shl     al, 1
        ror     dh, 1
        ror     dh, 1
        or      al, dh
        xchg    bl, bh
        mov     [h_p + 3], bx           ; the 256-byte sector: cylinder (2 bytes, the high one first), head << 6 | (sector - 1) << 1
        mov     [h_p + 5], al
.l:     call    tgt                     ; the DMA goes to the caller's buffer, or one sector through BOUNCE ([v_dir] = 0)
        mov     bl, 1
        cmp     byte [v_dir], 0
        je      .g
        mov     ax, [v_dlo]
        neg     ax
        shr     ah, 1                   ; AH = the 512-byte sectors up to the end of the 64KB page (0: 128)
        jnz     .c
        mov     ah, 127
.c:     mov     bl, [v_cnt]
        cmp     bl, ah
        jbe     .g
        mov     bl, ah
.g:     mov     al, 6                   ; the 8237: the channel 2 off, the flip-flop
        out     1Ah, al
        out     1Ch, al
        mov     ax, [v_dlo]
        out     14h, al
        mov     al, ah
        out     14h, al
        mov     al, 0FFh
        out     15h, al
        shl     bl, 1                   ; BL = the 256-byte sectors
        mov     [h_p + 6], bl
        mov     al, bl
        dec     ax
        out     15h, al
        mov     al, [v_bank]
        out     22h, al
        mov     ax, 2246h               ; read: the command 22h, the DMA to memory
        cmp     byte [v_op], 2
        je      .m
        mov     ax, 234Ah
.m:     out     1Bh, al
        mov     al, 2
        out     1Ah, al
        mov     al, ah
        mov     si, h_p
        mov     cx, 8
        call    hd_cmd
        jc      .e
        call    fin                     ; a read through BOUNCE: to the caller
        add     [h_p + 5], bl
        adc     byte [h_p + 4], 0
        adc     byte [h_p + 3], 0
        add     [v_bx + 1], bl
        shr     bl, 1
        sub     [v_cnt], bl
        jnz     .l
        jmp     rw.done
.e:     call    hd_mode
        mov     ah, 20h
        jmp     rw.fail

; INT 13h AH=08h, DL is not a floppy
hd_parm:
        push    bx
        call    hd_unit
        pop     bx
        xchg    ax, cx
        jcxz    .b
        dec     cx                      ; the last cylinder
        xchg    cl, ch
        ror     cl, 1
        ror     cl, 1
        or      cl, 32
        mov     dh, 3                   ; the last head
        mov     dl, [h_n]
        xor     ax, ax
        pop     ds
        retf    2
.b:     mov     ah, 1
        jmp     int13.err

; DL = the INT 13h unit -> AX = its cylinders (0: none), the drive for hd_cmd.  BX is changed
hd_unit:
        mov     bl, dl
        xor     bl, 80h
        xor     ax, ax
        cmp     bl, 4
        jae     .x
        mov     bh, ah
        shl     bx, 1
        shl     bx, 1
        mov     ax, [h_tab + bx + 2]
        mov     [h_sel], al
        mov     [h_p], ah
        or      ah, 70h
        mov     [h_m], ah
        mov     ax, [h_tab + bx]
.x:     ret

; the sector numbers of the drive are binary
hd_mode:
        mov     si, h_m
        mov     al, 11h
        mov     cx, 2
; the command AL with the CX parameter bytes at SI -> the 10 result bytes h_r; CF = failed.  BX, DI, BP are kept
hd_cmd: mov     ah, al
        mov     dx, MDCS
        mov     al, [h_sel]
        out     dx, al
        mov     dl, MDCC & 255
        mov     al, ah
        out     dx, al
.p:     call    .w
        lodsb
        out     dx, al
        loop    .p
        mov     si, h_r
        mov     cl, 10
.r:     call    .w
        in      al, dx
        mov     [si], al
        inc     si
        loop    .r
        test    byte [h_r], 80h
        jz      .x
        stc
.x:     ret
; wait for the data request, DX = the data port; a time-out ends hd_cmd with CF
.w:     push    cx
        mov     dx, MDCC
        db      0B4h                    ; mov ah, hd_tmo
hd_tmo: db      16
        xor     cx, cx
.w1:    in      al, dx
        test    al, 1
        jnz     .w2
        loop    .w1
        dec     ah
        jnz     .w1
        pop     cx
        pop     cx                      ; (the return address)
        mov     dl, MDCS & 255
        mov     al, 8                   ; abort
        out     dx, al
        stc
        ret
.w2:    inc     dx
        pop     cx
        ret

h_n:    db      0                       ; the hard disks
h_sel:  db      0                       ; the drive of the command: MDCS = the DMA channel 2 and its pair
h_m:    db      70h, 0                  ;   the parameters of the command 11h: + its unit
h_p:    times 8 db 0                    ;   the parameters of the other commands: its unit, ...
h_r:    times 10 db 0
