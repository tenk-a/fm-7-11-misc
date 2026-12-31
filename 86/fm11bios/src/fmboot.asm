; FMBOOT - stage 0 boot sector of the FM-11 MS-DOS (8088, 2HD)

        bits    16
        cpu     8086
        org     7C00h

RAMMAX  equ     0FC00h                  ; the probe stops before this block (the 16KB block FC00h-FFFFh holds the 4KB boot ROM at FF000h).
                                        ; F0000h-FBFFFh is RAM unless the machine has a BASIC ROM there (a rare model; it can be made RAM by a setting)

%ifdef BOOT2D
FCMD    equ     0FD18h                  ; the 2D mini FDC, DMA channel 0
FSID    equ     0FD1Ch
DMAA    equ     10h
DMAB    equ     20h
DMAM    equ     44h
DMAU    equ     0
%else
FCMD    equ     0FD30h
FSID    equ     0FD34h
DMAA    equ     12h
DMAB    equ     21h
DMAM    equ     45h
DMAU    equ     1
%endif
; every track of the 2HD disk is MFM, also the first one: 8 sectors of 1024 bytes (SEC1024), 15 of 512 (SEC512) or 26 of 256
%ifdef SEC1024
%ifndef BOOT2D
%define ROMREAD                         ; the shim is read with the calls of the boot ROM
%endif
%endif

        jmp     short code
        nop
        times   3Eh - ($ - $$) db 0     ; the BPB, filled in by mkfm11dos

code:
%ifndef BOOT2D
        mov     ax, cs                  ; a PC-98 can read this disk too: its boot ROM starts us at 1FC0h or above
        cmp     ax, 1000h
        jae     $
%endif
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
        mov     si, msg0                ; the sign of life, before anything else
        call    put
        ; the drive register (FD35h) stays as the boot ROM left it: the boot drive is selected (2HD: the drive number
        ; only, bits 7 and 6 clear) and its head is on cylinder 0
        ; the top of the RAM: the first 16 KB block (probed at the start of it, from 64 KB) that does not hold a value;
        ; the shim goes into the last 16 KB block below it (the unified shim: the last 18 KB; the DOS gets the memory below the shim)
        mov     ax, 1000h
        mov     es, ax
        mov     bx, [es:0]
        mov     word [es:0], 0A55Ah
        mov     dx, ax
.p:     add     dx, 400h
        cmp     dx, RAMMAX
        jae     .e
        mov     ds, dx
        mov     si, [0]
        mov     word [0], 5AA5h
        cmp     word [0], 5AA5h
        jne     .bad
        cmp     word [es:0], 0A55Ah     ; not a mirror of the first block
        jne     .bad
        mov     [0], si
        jmp     .p
.bad:   mov     [0], si
.e:     mov     [es:0], bx
        xor     ax, ax
        mov     ds, ax
        mov     es, ax
%ifdef UNIFIED
        sub     dx, 480h
%else
        sub     dx, 400h
%endif
        mov     [v_shim], dx
%ifdef BOOT2D
        ; the 2D boot disk (mkfm11dos --2d): MS-DOS boot sector = cylinder 38 side 0 sectors 1-2 -> 0000:7E00, the shim
        ; (11520 bytes: up to its resident tail) from sector 4: 13 + 16 + 16 sectors of 256 bytes
        mov     dx, FCMD + 3
        mov     al, 38
        out     dx, al
        mov     al, 1Eh                 ; seek
        call    fcmd
        mov     bx, 7E00h
        mov     cx, 2 << 8 | 1
        mov     ah, 40h
        call    load
        mov     es, [v_shim]
        xor     bx, bx
        mov     cx, 13 << 8 | 4
        mov     ah, 40h
        call    load
        mov     bx, 13 * 256
        mov     cx, 16 << 8 | 1
        mov     ah, 41h
        call    load
        mov     al, 5Eh                 ; step in (cylinder 39)
        call    fcmd
        mov     bx, 29 * 256
        mov     cx, 16 << 8 | 1
        mov     ah, 40h
        call    load
%elifdef SEC1024
        ; the boot ROM has read the whole sector 1: its second half is the MS-DOS boot sector, at 0000:7E00;
        ; the shim up to its resident tail (11520 bytes): cylinder 76, side 0 and the first 4 sectors of side 1
        mov     es, [v_shim]
        xor     bx, bx
        mov     cx, 8 << 8 | 1
        mov     ah, 40h
        call    load
        mov     bx, 8192
        mov     cx, 4 << 8 | 1
        mov     ah, 41h
        call    load
%elifdef SEC512
        ; cylinder 76: the MS-DOS boot sector (sector 1) -> 0000:7E00, then the shim up to its resident tail (11520 bytes)
        mov     dx, FCMD
        mov     al, 76
        call    seek
        mov     bx, 7E00h
        mov     cx, 1 << 8 | 1
        mov     ah, 40h
        call    load
        mov     es, [v_shim]
        xor     bx, bx
        mov     cx, 14 << 8 | 2
        mov     ah, 40h
        call    load
        mov     bx, 14 * 512
        mov     cx, 9 << 8 | 1
        mov     ah, 41h
        call    load
%else
        ; the MS-DOS boot sector: cylinder 75 side 1 sectors 13-14 -> 0000:7E00; the shim up to its resident tail (11520 bytes):
        ; cylinder 76, side 0 and the first 19 sectors of side 1
        mov     dx, FCMD
        mov     al, 75
        call    seek
        mov     bx, 7E00h
        mov     cx, 2 << 8 | 13
        mov     ah, 41h
        call    load
        mov     al, 76
        call    seek
        mov     es, [v_shim]
        xor     bx, bx
        mov     cx, 26 << 8 | 1
        mov     ah, 40h
        call    load
        mov     bx, 26 * 256
        mov     cx, 19 << 8 | 1
        mov     ah, 41h
        call    load
%endif
%ifdef ROMREAD
        mov     si, msg1
        call    put
%endif
        push    word [v_shim]           ; the shim; it does not return
        xor     ax, ax
        push    ax
        retf

%ifdef ROMREAD
; read CH sectors starting with sector CL of cylinder 76 to ES:BX with the 2HD calls of the boot ROM (FF00:000C read, FF00:000F restore);
; AH = 40h / 41h = side 0 / 1, MFM
load:   and     ah, 1
        mov     [v_pkt + 8], ah
        mov     [v_pkt + 7], cl
        mov     [v_pkt + 2], bx
        mov     [v_pkt + 4], es
        mov     word [v_pkt], 0
        mov     byte [v_pkt + 6], 76
        mov     byte [v_pkt + 0Bh], 1   ; MFM
        mov     dx, FSID + 1            ; the drive register
        in      al, dx
        and     al, 3
        mov     [v_pkt + 9], al
        mov     [v_cnt], ch
.l:     mov     byte [v_try], 10
.t:     mov     dx, v_pkt
        push    ds
        call    0FF00h:000Ch
        pop     ds
        jnc     .ok
        dec     byte [v_try]
        jz      fail
        mov     al, [v_pkt + 9]
        push    ds
        call    0FF00h:000Fh
        pop     ds
        jmp     .t
.ok:    add     word [v_pkt + 2], 1024
        inc     byte [v_pkt + 7]
        dec     byte [v_cnt]
        jnz     .l
        ret

; a sector cannot be read: "ROM ERR ee nn" (the error of the boot ROM, the sector), and stop
fail:   mov     al, [v_pkt + 1]
        mov     bl, [v_pkt + 7]
%else
; read CH sectors starting with sector CL of the cylinder to ES:BX; AH = the side register: 40h / 41h = side 0 / 1, MFM (FSID bit 6 = the
; density)
load:   mov     [v_side], ah
%ifdef SEC1024
%define SECLEN  1024
%elifdef SEC512
%define SECLEN  512
%else
%define SECLEN  256
%endif
%ifdef BOOT2D
%define SECLEN  256
%endif
        mov     si, SECLEN - 1          ; SI = the sector size - 1
        mov     di, bx                  ; [v_bank]:DI = the physical address = ES * 16 + BX
        mov     bx, cx                  ; BH = count, BL = sector
        mov     ax, es
        mov     dx, ax
        mov     cl, 4
        shl     ax, cl
        mov     cl, 12
        shr     dx, cl
        add     di, ax
        adc     dl, 0
        mov     [v_bank], dl
.l:     mov     bp, 10                  ; tries
.t:     out     1Ch, al                 ; the 8237 DMA controller, channel 1 (2D: 0) as the boot ROM: clear the flip-flop
        mov     ax, di
        out     DMAA, al
        mov     al, ah
        out     DMAA, al
        mov     ax, si
        out     DMAA + 1, al
        mov     al, ah
        out     DMAA + 1, al
        mov     al, [v_bank]
        out     DMAB, al
        mov     al, DMAM                ; single, address up, write to memory, the channel
        out     1Bh, al
        mov     al, DMAU                ; unmask the channel
        out     1Ah, al
        mov     dx, FSID
        mov     al, [v_side]
        out     dx, al
        dec     dx
        dec     dx                      ; FSEC
        mov     al, bl
        out     dx, al
        mov     al, 80h                 ; read sector
        call    fcmd
        test    al, 9Ch                 ; not ready, record not found, CRC, lost data
        jz      .ok
        dec     bp
        jz      fail
%ifndef BOOT2D
        inc     dx                      ; DX = FCMD after fcmd: the track register = the cylinder
        in      al, dx
        push    ax
        mov     al, 0Ah                 ; restore (as the boot ROM between its tries), seek back, and again
        call    fcmd                    ; (2D: again only, the head stays on cylinder 38 / 39)
        pop     ax
        call    seek
%endif
        jmp     .t
.ok:    inc     bx
        add     di, si
        inc     di
        dec     bh
        jnz     .l
        ret

%ifndef BOOT2D
; seek to the cylinder AL (DX = FCMD, as fcmd leaves it)
seek:   add     dl, 3
        out     dx, al
        mov     al, 1Eh
%endif
; give the FDC the command AL and wait for its end, as the boot ROM does: the IRQ bit of the FDC (FD37h bit 6), with
; a time-out of some seconds; AL = the status (80h after a time-out)
fcmd:   mov     dx, FCMD
        out     dx, al
        mov     dx, FCMD + 7
        mov     ah, 12
        xor     cx, cx
.l:     in      al, dx
        test    al, 40h
        jnz     .d
        loop    .l
        dec     ah
        jnz     .l
        mov     dx, FCMD
        mov     al, 0D0h                ; force interrupt: the command ends
        out     dx, al
        mov     al, 80h
        ret
.d:     mov     dx, FCMD
        in      al, dx
        ret

; a sector cannot be read: "FDC ERR ss nn" (AL = the FDC status, BL = the sector), and stop
fail:
%endif
        mov     di, msge + 9
        call    hex
        inc     di
        mov     al, bl
        call    hex
        mov     si, msge
        call    put
        jmp     $
hex:    push    ax
        mov     cl, 4
        shr     al, cl
        call    .n
        pop     ax
        and     al, 0Fh
.n:     add     al, 90h
        daa
        adc     al, 40h
        daa
        mov     [di], al
        inc     di
        ret

; show the string at SI (a count byte, then the characters) with the PUT command of the sub CPU; the control
; register gets 82h (halt) and 02h (run) as in the boot ROM: bit 1 stays set while the 8088 runs
put:    mov     dx, 0FD05h
.w:     in      al, dx
        shl     al, 1
        jc      .w                      ; busy
        mov     al, 82h
        out     dx, al
.h:     in      al, dx
        shl     al, 1
        jnc     .h                      ; not halted yet
        mov     dx, 0FC80h              ; the shared RAM: 0, 0, PUT, count, characters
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
%ifdef ROMREAD
msg1:   db      3, 'OK '
msge:   db      13, 'ROM ERR ee nn'
%else
msge:   db      13, 'FDC ERR ss nn'
%endif
v_side  equ     600h                    ; the variables, in the free RAM below the stack
v_bank  equ     601h
v_shim  equ     602h
%ifdef ROMREAD
v_cnt   equ     604h
v_try   equ     605h
v_pkt   equ     610h
%endif

        times   1FEh - ($ - $$) db 0
        dw      0AA55h
