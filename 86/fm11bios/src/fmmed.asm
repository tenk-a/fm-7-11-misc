; FMMED - 512/1024-byte sector 2HD media support (shim resident tail)

; rw: CX = cylinder / sector, DH = head, DL = the unit (0-3; exchanged by uxor after a 2D boot).  Goes on at rw.u0b.
med_drv:
        xor     dl, [uxor]
        mov     word [v_kind], 0D00h    ; units 0, 1: the 2HD FDC (kind 0, 13 sectors); 2, 3: the 2D mini FDC (kind 1, 8 sectors)
        mov     word [v_fb], FCMD
        mov     byte [v_cyl], 81
        cmp     dl, 2
        jb      .u0
        sub     dl, 2
        mov     word [v_kind], 0801h
        mov     word [v_fb], 0FD18h
        mov     byte [v_cyl], 39
.u0:    mov     [v_drv], dl
med_hook:
        mov     word [v_pfn], phys
        cmp     byte [v_kind], 0
        jne     .r
        mov     bl, dl
        xor     bh, bh
        mov     al, [m_med + bx]
        cmp     al, 0FFh
        je      .det
        cmp     cx, 1                   ; cylinder 0, sector 1, head 0: the boot sector (the disk may have been changed)
        jne     .use
        or      dh, dh
        jnz     .use
.det:   call    detect
.use:   mov     [v_gen], al
        test    dh, 80h
        jz      .dos
        mov     [STKTOP - 5], al        ; raw (DH bit 7): the DH of the caller = the kind
        mov     byte [c_drv], 0FFh      ; (the disk may have been changed)
        mov     word [v_pfn], rphys
        jmp     short .k3
.dos:   or      al, al
        jz      .r
        mov     word [v_pfn], gphys
        cmp     al, 6                   ; 6: 13 sectors, cylinders 0-81 (as set above)
        je      .r
        mov     word [v_spt], 5140h     ; (v_spt, v_cyl) 2: 64 sectors (the sector is the DOS one: LBA = track * 64 + sector - 1), cylinders 0-81
        cmp     al, 3
        je      .k3
        cmp     al, 4
        jb      .r
        mov     word [v_spt], 510Fh     ; 4: the FM boot track, then 15 sectors of 512 bytes per track; 5: 8 sectors of 1024 bytes; cylinders 0-81
        je      .r
.k3:    mov     byte [v_spt], 16
.r:     jmp     rw.u0b

; ES = 0: the equipment word 0040:0010 = 00C1h (4 floppies) when the sector register of the other FDC (the 2D FD1Ah,
; after a 2D boot the 2HD FD32h) keeps a byte over a write of another byte to the next register, else 0041h (2 floppies)
eq2d:   mov     ah, 41h
        cmp     [cs:eqw], ah
        je      .s
        mov     dx, 0FD1Ah
        cmp     byte [cs:uxor], 0
        je      .p
        mov     dx, 0FD32h
.p:     mov     al, 5Ah
        out     dx, al
        inc     dx
        not     al
        out     dx, al
        dec     dx
        in      al, dx
        cmp     al, 5Ah
        jne     .s
        mov     ah, 0C1h
.s:     mov     [es:410h], ah
        mov     [cs:eqw], ah
        ret
eqw:    dw      00C1h

; CX = the bytes of the DMA (1024: MFM, 255: FM) -> the sector 1 of the track 0 into the buffer, which is filled with A5h before; the bytes
; that changed tell the length.  AL = 0 (128 bytes) 1 (256) 2 (512) 3 (1024), CF = no sector
probe:  mov     [v_usize], cx
        mov     di, BOUNCE
        mov     cx, 512
        mov     ax, 0A5A5h
        cld
        rep     stosw
        call    fdcprobe
        jc      .f
        mov     di, BOUNCE + 1023
        mov     cx, 1024
        mov     al, 0A5h
        std
        repe    scasb
        cld
        je      .f
        mov     al, 3                   ; CX = the offset of the last changed byte
.n:     test    ch, 2
        jnz     .ok
        shl     cx, 1
        dec     al
        jnz     .n
.ok:    clc
        ret
.f:     stc
        ret

; AL = the kind of the medium in the drive [v_drv] (BX = the same); CX, DX are kept
detect: push    cx
        push    dx
        push    es
        push    word [v_op]
        mov     byte [v_op], 2
        mov     byte [v_g], 0
        mov     byte [v_s2], 1
        mov     word [v_boff], 0
        push    cs
        pop     es
        call    b_on
        mov     cx, 255                 ; an FM-11 disk (the FM boot track) first, when the drive had one
        test    byte [m_med + bx], 2    ; (the kinds 0, 4, 5)
        jz      .t
        mov     cx, 1024
.t:     call    probe
        jnc     .s
.o:     mov     cx, [v_usize]
        xor     cx, 1024 ^ 255          ; the other density
        call    probe
        jnc     .s
        xor     al, al
.s:     cmp     al, 1
        jb      .b
        ja      .m
        cmp     byte [v_usize], 255     ; more than 128 bytes with FM (an emulator that does not look at the density): again with MFM
        je      .o
        mov     al, 6                   ; 256 bytes on the track 0 too
        jmp     short .m
.b:
        mov     byte [v_g], 1           ; an FM boot track: the sectors of the track 1 tell the format (256: the FM-11 one, 512: kind 4)
        mov     cx, 1024
        call    probe
        mov     byte [v_g], 0
        jc      .z
        dec     al                      ; 256 bytes: kind 0
        jz      .m
        add     al, 3                   ; 512 bytes: kind 4, 1024: kind 5
        jmp     short .m
.z:     mov     al, 0FFh                ; nothing could be read: the kind stays unknown, this access goes on as the kind 0
.m:     mov     bl, [v_drv]
        xor     bh, bh
        mov     [m_med + bx], al
        inc     al
        jz      .u
        dec     al
.u:     pop     word [v_op]
        pop     es
        pop     dx
        pop     cx
        ret

; raw: [v_lsec] = 2048 + the physical track * 16 + the 512-byte piece of the track, the SI of the call = the sector length (128 FM, 256, 512,
; 1024); a piece of 128-byte sectors starts at sector 23 at most (the FM boot track: 26 sectors)
rphys:  mov     ax, [v_lsec]
        sub     ax, 2048
        mov     cx, [STKTOP - 8]
        cmp     ch, 4
        je      gphys.q
        mov     [v_usize], cx
        mov     dx, ax
        mov     cl, 4
        shr     ax, cl
        mov     [v_g], al
        mov     cl, ch
        mov     al, 4
        shr     al, cl
        and     dl, 15
        mul     dl
        inc     ax
        or      ch, ch
        jnz     .s
        cmp     al, 23
        jbe     .s
        mov     al, 23
.s:     mov     [v_s2], al
        jmp     phys.go

; instead of phys for a medium of the kinds 2 to 6: the DOS sector [v_lsec] <-> the caller's buffer.  A 1024-byte sector (.q) goes through
; BOUNCE, which keeps it for the other half; two pieces that are one whole sector go by one DMA to the caller's buffer (rw skips the 2nd)
gphys:  mov     ax, [v_lsec]
        cmp     byte [v_gen], 4
        jb      .k23
        cmp     byte [v_gen], 6
        je      phys.lin
        or      ax, ax
        jnz     .k45
        jmp     phys                    ; the boot sector: the 128-byte sectors of the boot track
.k45:   dec     ax                      ; the piece n of the data tracks
        cmp     byte [v_gen], 5
        jne     .k4
        add     ax, 32                  ; as the 1024-byte media (their pieces start at the physical track 2 * 16)
        jmp     short .q
.k4:    xor     dx, dx
        mov     cx, 15
        div     cx                      ; AX = the data track, DX = the sector in it
        add     ax, 2                   ; the boot track is 0, the track 1 holds the rest of the shim
        mov     [v_g], al
        inc     dl
        mov     [v_s2], dl
.f512:  mov     word [v_usize], 512
        jmp     phys.go
.k23:   cmp     byte [v_gen], 3
        je      .k3
        mov     dl, al
        and     dl, 63
        inc     dl
        mov     [v_s2], dl
        mov     cl, 6
        shr     ax, cl
        mov     [v_g], al
        jmp     short .f512
.k3:    or      ax, ax
        jz      .q
        inc     ax                      ; the piece of the track stream: the DOS sector 0 is the first half of the boot sector
.q:     mov     dx, ax
        mov     cl, 4
        shr     ax, cl
        mov     [v_g], al               ; the track (cylinder * 2 + head): 16 pieces
        mov     al, dl
        and     al, 1
        mov     ah, al
        shl     ah, 1                   ; AH = 2 for the second half of a sector: AX = 0 or 200h
        xor     al, al
        mov     [v_hoff], ax
        shr     dl, 1
        and     dl, 7
        inc     dl
        mov     [v_s2], dl
        mov     word [v_usize], 1024
        mov     word [v_boff], 0
        or      ax, ax
        jnz     .h
        cmp     byte [v_cnt], 2
        jb      .h
        cmp     [v_lsec], ax
        je      .h
        call    uadr
        cmp     ax, 0FC00h
        ja      .h
        call    b_set
        cmp     byte [v_op], 3
        jne     .d
        mov     byte [c_drv], 0FFh
.d:     call    fdcunit
        jc      .x
        add     word [v_bx], 512
        inc     word [v_lsec]
        dec     byte [v_cnt]
        clc
.x:     ret
.h:     call    b_dma
        call    fill                    ; (a write: the other half of the sector must stay: it is read first unless it is there)
        jc      .x
        mov     si, [v_hoff]
        add     si, BOUNCE
        push    es
        cmp     byte [v_op], 3
        je      .w
        cmp     word [v_lsec], 0
        jne     .c
        call    bpbconv
.c:     les     di, [v_bx]
        mov     cx, 256
        cld
        rep     movsw
        pop     es
        clc
        ret
.w:     mov     di, si
        mov     bx, [v_lsec]
        push    ds
        push    cs
        pop     es
        lds     si, [v_bx]
        mov     cx, 512
        cld
        or      bx, bx
        jnz     .wa
        mov     cx, 8                   ; the boot sector: 08h-23h (the end of the OEM name, the BPB) stay the ones on the disk (bpbconv)
        rep     movsb
        add     si, 1Ch
        add     di, 1Ch
        mov     cx, 512 - 24h
.wa:    rep     movsb
        pop     ds
        pop     es
        call    fdcunit
        jnc     .x
        mov     byte [c_drv], 0FFh
        ret

; the 1024-byte sector [v_drv] / [v_g] / [v_s2] into BOUNCE, unless the last read or write left it there; CF = error
fill:   mov     ax, [v_g]               ; (v_g, v_s2)
        mov     dl, [v_drv]
        cmp     dl, [c_drv]
        jne     .rd
        cmp     ax, [c_gs]
        je      .hit
.rd:    mov     byte [c_drv], 0FFh
        push    word [v_op]
        mov     byte [v_op], 2
        call    fdcunit
        pop     word [v_op]
        jc      .e
        mov     ax, [v_g]
        mov     [c_gs], ax
        mov     al, [v_drv]
        mov     [c_drv], al
.hit:   clc
.e:     ret

; the BPB of 1024-byte sectors in BOUNCE (the boot sector) -> 512-byte sectors (1 reserved: IO.SYS takes 1 for a diskette); the OEM name ends in
; "3.3" (with the bit 0 of the media byte clear, IO.SYS takes a medium of an older OEM name for a single sided one of 1 sector per cluster); the
; media byte stays (= the FAT ID)
bpbconv:
        mov     byte [c_drv], 0FFh
        cmp     word [BOUNCE + 0Bh], 1024
        jne     .r
        mov     word [BOUNCE + 0Bh], 512
        shl     byte [BOUNCE + 0Dh], 1
        mov     word [BOUNCE + 0Eh], 1
        shl     word [BOUNCE + 16h], 1
        mov     ax, [BOUNCE + 13h]
        add     ax, ax
        dec     ax
        mov     [BOUNCE + 13h], ax
        shl     byte [BOUNCE + 18h], 1
        mov     al, [BOUNCE + 15h]      ; a media byte that is not F0h-FFh (IO.SYS drops such a BPB) becomes FEh
        or      al, 0Fh
        inc     al
        jz      .mb
        mov     byte [BOUNCE + 15h], 0FEh
.mb:    mov     ax, '3.'
        mov     [BOUNCE + 8], ax
        mov     [BOUNCE + 0Ah], al
.r:     ret
