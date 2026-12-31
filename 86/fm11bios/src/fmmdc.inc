; The FM-11 hard disk controller (MDC) with the 8237 channel 2, shared by FMHD.SYS and FMHDFMT.COM (DS = CS, DF = 0)

MDCC    equ     0FDC0h                  ; command / status
MDCS    equ     0FDC2h                  ; select
HDVOL   equ     32                      ; the first 256-byte sector of the volume

; wait for the data request; CF = time-out, DX = MDCC, AL changed
hd_wait:
        push    cx
        push    bx
        mov     bl, [hd_tmo]
        mov     dx, MDCC
.o:     xor     cx, cx
.w:     in      al, dx
        test    al, 1
        jnz     .r
        loop    .w
        dec     bl
        jnz     .o
        stc
.r:     pop     bx
        pop     cx
        ret

; command AL with the CX bytes of hd_parm -> hd_res; CF = failed.  BX, DI, BP kept
hd_cmd: mov     ah, al
        mov     dx, MDCS
%ifdef HD_DRIVES
        mov     al, [hd_drv]
        shr     al, 1                   ; the pair of the drive
        or      al, 20h
%else
        mov     al, 20h                 ; DMA channel 2, the drives 0 and 1
%endif
        out     dx, al
        dec     dx
        dec     dx
        mov     al, ah
        out     dx, al
        mov     si, hd_parm
%ifdef HD_DRIVES
        mov     al, [hd_drv]
        and     al, 1                   ; its unit
        or      [si], al
%endif
.p:     call    hd_wait
        jc      .to
        lodsb
        inc     dx
        out     dx, al
        loop    .p
        mov     si, hd_res
        mov     cl, 10
.r:     call    hd_wait
        jc      .to
        inc     dx
        in      al, dx
        mov     [si], al
        inc     si
        loop    .r
        test    byte [hd_res], 80h
        jz      .x
        stc
.x:     ret
.to:    mov     dx, MDCS
        mov     al, 8                   ; abort
        out     dx, al
        mov     word [hd_res + 1], 0280h        ; as "drive not ready"
        stc
        ret

; binary sector numbers for the drive
hd_mode:
        mov     word [hd_parm], 0070h
        mov     al, 11h
        mov     cx, 2
        jmp     hd_cmd

; BL (1-255) sectors at hd_lba <-> DL:AX (within a 64KB page); CF = failed.  BX kept
hd_xfer:
        mov     [x_pa], ax
        mov     [x_pb], dl
        mov     byte [x_try], 3
.t:     mov     al, 6
        out     1Ah, al
        out     1Ch, al
        mov     ax, [x_pa]
        out     14h, al
        mov     al, ah
        out     14h, al
        mov     al, 0FFh
        out     15h, al
        mov     al, bl
        dec     al
        out     15h, al
        mov     al, [x_pb]
        out     22h, al
        mov     al, 46h                 ; to memory
        cmp     byte [hd_op], 22h
        je      .m
        mov     al, 4Ah                 ; from memory
.m:     out     1Bh, al
        mov     al, 2
        out     1Ah, al
        mov     word [hd_parm], 0
        mov     ax, [hd_lba + 2]
        xchg    al, ah
        mov     [hd_parm + 2], ax
        mov     ax, [hd_lba]
        xchg    al, ah
        mov     [hd_parm + 4], ax
        mov     [hd_parm + 6], bl
        mov     byte [hd_parm + 7], 0
        mov     al, [hd_op]
        mov     cx, 8
        call    hd_cmd
        jnc     .r
        push    word [hd_res + 1]
        call    hd_mode
        pop     word [hd_res + 1]
        jc      .r
        dec     byte [x_try]
        jnz     .t
        stc
.r:     ret

; hd_op (22h read, 23h write) hd_n sectors at hd_lba, the physical address hd_pb:hd_pa; CF = failed, hd_n = the sectors left
hd_rw:  mov     ax, [hd_n]
        or      ax, ax
        jz      .r
        mov     bx, [hd_pa]
        neg     bx
        mov     bl, bh
        mov     bh, 0
        jnz     .c
        mov     bl, 255                 ; a whole page
.c:     cmp     bx, ax
        jbe     .k
        mov     bx, ax
.k:     or      bx, bx
        jz      .bnc
        mov     ax, [hd_pa]
        mov     dl, [hd_pb]
        call    hd_xfer
        jc      .r
.adv:   add     [hd_lba], bx
        adc     word [hd_lba + 2], 0
        sub     [hd_n], bx
        mov     bh, bl
        mov     bl, 0
        add     [hd_pa], bx
        adc     byte [hd_pb], 0
        jmp     hd_rw
.bnc:   cmp     byte [hd_op], 22h       ; the sector crosses a page
        je      .b1
        call    hd_ptr
        mov     si, di
        mov     di, [b_off]
        push    ds
        push    es
        pop     ds
        pop     es
        mov     cx, 128
        rep     movsw
        push    es
        pop     ds
.b1:    mov     ax, [b_pa]
        mov     dl, [b_pb]
        mov     bx, 1
        call    hd_xfer
        jc      .r
        cmp     byte [hd_op], 22h
        jne     .adv
        call    hd_ptr
        mov     si, [b_off]
        mov     cx, 128
        rep     movsw
        jmp     .adv
.r:     ret

; ES:DI = hd_pb:hd_pa
hd_ptr: mov     dx, [hd_pa]
        mov     di, dx
        and     di, 15
        mov     cl, 4
        shr     dx, cl
        mov     ah, [hd_pb]
        mov     al, 0
        shl     ah, cl
        or      ax, dx
        mov     es, ax
        ret

%ifdef HD_DRIVES
hd_drv: db      0                       ; the drive (0-3); without HD_DRIVES always the drive 0
%endif
hd_tmo: db      16
hd_op:  db      0
hd_n:   dw      0
hd_lba: dd      0
hd_pa:  dw      0
hd_pb:  db      0
hd_parm: times 8 db 0
hd_res: times 10 db 0
x_pa:   dw      0
x_pb:   db      0
x_try:  db      0
b_off:  dw      0
b_pa:   dw      0
b_pb:   db      0

; the bounce buffer: 256 bytes in the 511 at CS:AX that do not cross a 64KB page
%macro HD_BNCINIT 0
bnc_init:
        mov     dx, cs
        mov     cl, 4
        rol     dx, cl
        mov     bl, dl
        and     bl, 15
        and     dl, 0F0h
        add     dx, ax
        adc     bl, 0
        cmp     dx, 0FF00h
        jbe     .k
        sub     ax, dx
        xor     dx, dx
        inc     bx
.k:     mov     [b_off], ax
        mov     [b_pa], dx
        mov     [b_pb], bl
        ret
%endmacro
