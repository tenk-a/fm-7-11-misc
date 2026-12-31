; FMBOOTHD - stage 0 of the FM-11 MS-DOS on the hard disk: its first 512 bytes, with the partition table

        bits    16
        cpu     8086
        org     7C00h

RAMMAX  equ     0FC00h                  ; (as fmboot.asm)
MDCC    equ     0FDC0h                  ; the hard disk controller: command / status
MDCS    equ     0FDC2h                  ; select
SHIMSEC equ     3                       ; the shim starts at this 256-byte sector (its 6809 routine: at the 512-byte sector 24)
SHIMN   equ     45                      ; the sectors of its resident part (11520 bytes)
RES     equ     600h                    ; the 10 result bytes of a command

        jmp     0:go                    ; the ROM starts us at 07C0:0000: make it 0000:7Cxx
go:     cli
        xor     ax, ax
        mov     ds, ax
        mov     es, ax
        mov     ss, ax
        mov     sp, 7C00h
        cld
        mov     dx, 0FD02h              ; no interrupts
        out     dx, al
        mov     si, msg0
        call    put
        mov     al, bh                  ; BH = the drive that the ROM started (0-3, the DIP switches): its unit, its pair
        and     al, 1
        or      [p_mode], al
        mov     [p_rw], al
        shr     bh, 1
        or      [sel], bh
        ; the top of the RAM, as fmboot.asm: the shim goes into the last 18 KB below it
        xor     si, si
        mov     ax, 1000h
        mov     es, ax
        mov     bx, [es:si]
        mov     word [es:si], 0A55Ah
        mov     dx, ax
.p:     add     dx, 400h
        cmp     dx, RAMMAX
        jae     .e
        mov     ds, dx
        mov     di, [si]
        mov     word [si], 5AA5h
        cmp     word [si], 5AA5h
        jne     .bad
        cmp     word [es:si], 0A55Ah
        jne     .bad
        mov     [si], di
        jmp     .p
.bad:   mov     [si], di
.e:     mov     [es:si], bx
        xor     ax, ax
        mov     ds, ax
        mov     es, ax
        sub     dx, 480h
        mov     bp, dx                  ; BP = the segment of the shim
        mov     si, p_mode              ; the sector numbers are binary
        mov     al, 11h
        mov     cx, 2
        call    cmd
        ; the shim -> BP:0, in parts that do not cross a 64KB page of the DMA
        mov     ax, bp
        mov     cl, 4
        rol     ax, cl
        mov     dl, al
        and     dl, 0Fh                 ; DL:DI = the physical address
        and     al, 0F0h
        mov     di, ax
        mov     bh, SHIMN
.sl:    mov     ax, di
        neg     ax
        mov     bl, bh
        jz      .s1
        cmp     ah, bh                  ; AH = the sectors up to the end of the page
        jae     .s1
        mov     bl, ah
.s1:    call    read
        add     [p_rw + 5], bl
        mov     ah, bl
        xor     al, al
        add     di, ax
        adc     dl, 0
        sub     bh, bl
        jnz     .sl
        ; the DOS boot sector: the first sector of the active partition -> 0000:7E00
        mov     si, ptab - 16
.pt:    add     si, 16
        cmp     si, ptab + 64
        je      fail
        cmp     byte [si], 80h
        jne     .pt
        mov     ax, [si + 8]
        mov     dx, [si + 10]
        shl     ax, 1                   ; 512-byte sectors -> 256
        rcl     dx, 1
        xchg    al, ah
        xchg    dl, dh
        mov     [p_rw + 2], dx
        mov     [p_rw + 4], ax
        xor     dl, dl
        mov     di, 7E00h
        mov     bl, 2
        call    read
        mov     es, bp
        mov     si, bootu               ; to the shim (fmbios.asm, its offset 0Bh): the boot disk is the INT 13h unit 80h, this drive
        mov     di, 0Bh
        mov     cl, 5                   ; (CX = 0 after cmd)
        rep     movsb
        push    es
        push    cx
        retf

; read BL sectors of 256 bytes, the sector number at p_rw + 2 (4 bytes, the high one first), to the physical address DL:DI
read:   push    dx
        push    di
        mov     al, 6                   ; the 8237: the channel 2 off, the flip-flop
        out     1Ah, al
        out     1Ch, al
        mov     ax, di
        out     14h, al
        mov     al, ah
        out     14h, al
        mov     al, 0FFh
        out     15h, al
        mov     al, bl
        dec     ax
        out     15h, al
        mov     al, dl
        out     22h, al
        mov     al, 46h                 ; to memory
        out     1Bh, al
        mov     al, 2
        out     1Ah, al
        mov     [p_rw + 6], bl
        mov     si, p_rw
        mov     al, 22h
        mov     cx, 8
        call    cmd
        pop     di
        pop     dx
        ret

; the command AL with the CX parameter bytes at SI; it does not come back after an error
cmd:    mov     ah, al
        mov     dx, MDCS
        mov     al, [sel]
        out     dx, al
        mov     dl, MDCC & 255
        mov     al, ah
        out     dx, al
.p:     call    drq
        lodsb
        out     dx, al
        loop    .p
        mov     di, RES
        mov     cl, 10
.r:     call    drq
        in      al, dx
        stosb
        loop    .r
        test    byte [RES], 80h
        jnz     fail
        ret

; wait for the data request of the MDC: DX = its data port
drq:    push    cx
        mov     dx, MDCC
        mov     ah, 16
        xor     cx, cx
.l:     in      al, dx
        test    al, 1
        jnz     drqk
        loop    .l
        dec     ah
        jnz     .l
fail:   mov     si, msge                ; "HDD ERR", and stop
        call    put
        jmp     $
drqk:   inc     dx
        pop     cx
        ret

; show the string at SI (a count byte, then the characters) with the PUT command of the sub CPU, as fmboot.asm
put:    mov     dx, 0FD05h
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
        lodsb
        mov     cl, al
        xor     ch, ch
        inc     dx
        out     dx, al
.c:     inc     dx
        lodsb
        out     dx, al
        loop    .c
        mov     dx, 0FD05h
        mov     al, 2
        out     dx, al
        ret

msg0:   db      8, 'FM11DOS '
msge:   db      7, 'HDD ERR'
bootu:  db      80h                     ; the first 5 bytes from here go to the shim
        dw      1024                    ; (the cylinders, until the shim knows them)
sel:    db      20h                     ; MDCS: the DMA channel 2, the pair of the drive
p_rw:   db      0, 0, 0, 0, 0, SHIMSEC, 0, 0    ; the unit, ...
p_mode: db      70h, 0                  ; + the unit

        times   1BEh - ($ - $$) db 0
ptab:   times 64 db 0                   ; the partition table (mkfm11dos)
        dw      0AA55h
