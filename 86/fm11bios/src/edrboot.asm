; EDRBOOT - FAT12 boot sector for Enhanced DR-DOS on the FM-11 (replaces MSBOOT.BIN in the mkfm11dos image)
;
; Started by the shim at 0000:7C00 (DL = 0, or 80h: the hard disk).  Copies itself to 1800:0000 (the kernel is loaded over 7C00),
; reads the FAT, takes the first root directory entry (must be IO.SYS), loads the whole file along its
; cluster chain to 0070:0000 (512 bytes per INT 13h call) and starts it with the EDR load protocol
; (CS = 70h = BIO_SEG, DL = unit; BL = unit too; DS:BP = the boot sector copy with the BPB).
; At BIO_SEG an uncompressed kernel skips its relocation through TEMP_RELOC_SEG (2000h), which would
; overwrite the 18 KB shim at the top of a RAM of 224 KB or less (79 KB copied to 20000h-33C00h).
;
; nasm -f bin -o edrboot.bin edrboot.asm      (mkfm11dos patches the BPB at 0Bh-3Dh and writes 55AAh)

        bits    16
        cpu     8086
        org     0

LDSEG   equ     1800h
FATBUF  equ     200h
ROOTBUF equ     2000h

        jmp     short start
        nop
        times   3Eh - ($ - $$) db 0

start:  cli
        xor     ax, ax
        mov     ds, ax
        mov     ss, ax
        mov     sp, 7C00h
        mov     si, 7C00h
        mov     ax, LDSEG
        mov     es, ax
        xor     di, di
        mov     cx, 256
        cld
        rep movsw
        jmp     LDSEG:go

go:     mov     ax, cs
        mov     ds, ax
        mov     ss, ax
        mov     sp, 0FFF0h
        sti
        mov     [drive], dl
        mov     ax, cs
        mov     es, ax
        ; the FAT (all of it) at FATBUF
        mov     ax, [0Eh]
        mov     bx, FATBUF
        mov     cx, [16h]
.f:     call    read1
        inc     ax
        add     bx, 200h
        loop    .f
        ; root directory
        mov     al, [10h]
        xor     ah, ah
        mul     word [16h]
        add     ax, [0Eh]
        mov     [rootlba], ax
        mov     cx, [11h]
        add     cx, 15
        mov     dl, 4
        xchg    cx, dx                  ; CL = 4, DX = entries + 15
        shr     dx, cl                  ; DX = root directory sectors
        add     ax, dx
        mov     [datalba], ax
        mov     ax, [rootlba]
        mov     bx, ROOTBUF
        call    read1
        mov     si, ROOTBUF
        mov     di, fname
        mov     cx, 11
        repe cmpsb
        jne     fail
        mov     ax, [ROOTBUF + 1Ah]     ; first cluster
        mov     word [lseg], 70h
.cl:    push    ax
        sub     ax, 2
        xor     bh, bh
        mov     bl, [0Dh]
        mul     bx
        add     ax, [datalba]
        xor     ch, ch
        mov     cl, [0Dh]
.sc:    mov     es, [lseg]
        xor     bx, bx
        call    read1
        add     word [lseg], 20h
        inc     ax
        loop    .sc
        pop     ax
        ; next cluster (FAT12)
        mov     si, ax
        shr     si, 1
        add     si, ax
        mov     dx, [si + FATBUF]
        test    al, 1
        jz      .ev
        mov     cl, 4
        shr     dx, cl
.ev:    and     dh, 0Fh
        mov     ax, dx
        cmp     ax, 0FF8h
        jb      .cl
        mov     dl, [drive]
        mov     bl, dl
        xor     bp, bp
        jmp     70h:0

; read the sector LBA AX to ES:BX (all registers kept)
read1:  push    ax
        push    bx
        push    cx
        push    dx
        xor     dx, dx
        add     ax, [1Ch]               ; the sectors before the volume
        div     word [18h]
        inc     dl
        mov     bp, dx
        xor     dx, dx
        div     word [1Ah]
        xchg    al, ah
        mov     cl, 6
        shl     al, cl
        mov     cx, ax                  ; CH = the cylinder, its bits 8-9 in CL with the sector
        or      cx, bp
        mov     dh, dl
        mov     dl, [drive]
        mov     ax, 0201h
        int     13h
        jc      fail
        pop     dx
        pop     cx
        pop     bx
        pop     ax
        ret

fail:   mov     ax, 0E45h
        int     10h
        jmp     $

drive:  db      0
rootlba: dw     0
datalba: dw     0
lseg:    dw      0
fname:  db      'IO      SYS'

        times   509 - ($ - $$) db 0
        db      4                       ; the hard disks that the DOS can use (fmhdinit.asm)
        dw      0AA55h
