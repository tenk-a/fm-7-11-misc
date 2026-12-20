; FMHDFMT.COM - makes the DOS volume of FMHD.SYS on the FM-11 hard disk (MDC, drive 0)

        bits    16
        cpu     8086
        org     100h

ZN      equ     32                      ; the 256-byte sectors of zbuf

start:  cld
        mov     si, 81h
.a:     lodsb
        cmp     al, ' '
        je      .a
        cmp     al, 9
        je      .a
        cmp     al, 13
        je      .go
        cmp     al, '/'
        jne     usage
        lodsb
        and     al, 0DFh
        cmp     al, 'F'
        jne     usage
.b:     lodsb
        cmp     al, ' '
        je      .b
        cmp     al, 13
        jne     usage
        mov     byte [f_fmt], 1
.go:    mov     ax, bbuf
        call    bnc_init
        mov     byte [hd_tmo], 1
        call    hd_mode
        mov     byte [hd_tmo], 16
        mov     dx, msg_none
        jc      quit
        xor     ax, ax
        mov     [hd_parm], ax
        mov     al, 14h                 ; the type of the drive
        mov     cx, 2
        call    hd_cmd
        mov     dx, msg_none
        jc      quit
        mov     al, [hd_res + 4]
        mov     di, types
        mov     cx, NTYPES
.t:     cmp     al, [di]
        je      .tf
        add     di, TYPELEN
        loop    .t
        mov     dx, msg_type
        jmp     quit
.tf:    mov     si, di
        mov     di, ty
        mov     cx, TYPELEN
        rep     movsb
        mov     dx, msg_disk
        call    puts
        mov     si, ty + 1
        mov     cx, 6
.n:     lodsb
        call    putc
        loop    .n
        mov     dx, msg_vol
        call    puts
        mov     ax, [ty_tot]
        shr     ax, 1
        cmp     byte [ty_bits], '0'
        jne     .kb
        shr     ax, 1
.kb:    call    putn
        mov     dx, msg_kb
        call    puts

        mov     byte [hd_op], 22h       ; what is on it
        xor     ax, ax
        mov     cx, ZN
        mov     si, zbuf
        call    io
        jc      rderr
        mov     ax, HDVOL
        mov     cx, 1
        mov     si, zbuf + ZN * 256
        call    io
        jc      rderr
        mov     dx, msg_dos
        mov     si, zbuf + ZN * 256 + 0Bh
        cmp     byte [si], 0
        jne     .od
        mov     al, [si + 1]
        dec     ax
        cmp     al, 1
        ja      .od
        cmp     byte [si + 0Ah], 0F8h
        je      .w
.od:    cmp     byte [zbuf], 0EBh
        jne     .nd
        mov     ax, [zbuf + 8]
        or      ax, [zbuf + 0Eh]
        jnz     .nd
        cmp     word [zbuf + 0Ah], 32
        jne     .nd
        cmp     byte [zbuf + 8 * 256], 0F8h
        je      .w
.nd:    mov     dx, msg_other
        mov     di, zbuf
        mov     cx, (ZN + 1) * 128
        xor     ax, ax
        repe    scasw
        jne     .w
        mov     dx, msg_empty
.w:     call    puts
        cmp     byte [f_fmt], 0
        mov     dx, msg_how
        je      quit

        mov     dx, msg_ask
        call    puts
        mov     dx, line
        mov     ah, 0Ah
        int     21h
        mov     dx, msg_nl
        call    puts
        mov     dx, msg_no
        cmp     byte [line + 1], 6
        jne     quit
        mov     si, line + 2
        mov     di, word_fmt
        mov     cx, 6
.c:     lodsb
        and     al, 0DFh
        scasb
        jne     quit
        loop    .c

        mov     ah, 0Dh
        int     21h
        mov     byte [hd_op], 23h
        mov     di, zbuf
        mov     cx, ZN * 128
        xor     ax, ax
        rep     stosw
        mov     bx, [ty_fat]            ; the boot sector, the FATs, the root directory: zeros
        shl     bx, 1
        add     bx, 33
        shl     bx, 1
        mov     ax, HDVOL
        cmp     byte [ty_bits], '0'
        jne     .z
        mov     bx, 8 + 24 * 2 + 64
        xor     ax, ax
.z:     mov     cx, ZN
        cmp     cx, bx
        jbe     .z1
        mov     cx, bx
.z1:    push    ax
        push    bx
        push    cx
        mov     si, zbuf
        call    io
        pop     cx
        pop     bx
        pop     ax
        jc      wrerr
        add     ax, cx
        sub     bx, cx
        jnz     .z

        mov     word [zbuf], 0FFF8h
        mov     word [zbuf + 2], 00FFh
        cmp     byte [ty_bits], '6'
        jne     .f
        mov     byte [zbuf + 3], 0FFh
.f:     cmp     byte [ty_bits], '0'
        jne     .f2
        mov     ax, 8
        call    fat
        jc      wrerr
        mov     ax, 8 + 24
        call    fat
        jc      wrerr
        mov     al, [ty_hd]
        mov     [oboot + 0Ch], al
        xor     ax, ax
        mov     cx, 1
        mov     si, oboot
        jmp     short .boot
.f2:    mov     ax, HDVOL + 2
        call    fat
        jc      wrerr
        mov     ax, [ty_fat]
        shl     ax, 1
        add     ax, HDVOL + 2
        call    fat
        jc      wrerr

        mov     al, [ty_spc]
        mov     [boot + 0Dh], al
        mov     ax, [ty_tot]
        mov     [boot + 13h], ax
        mov     ax, [ty_fat]
        mov     [boot + 16h], ax
        mov     al, [ty_hd]
        mov     [boot + 1Ah], al
        mov     al, [ty_bits]
        mov     [boot + 3Ah], al
        mov     ah, 2Ch
        int     21h
        mov     [boot + 27h], dx
        mov     [boot + 29h], cx
        mov     ah, 2Ah
        int     21h
        add     [boot + 27h], cx
        add     [boot + 29h], dx
        mov     ax, HDVOL               ; the boot sector is the last
        mov     cx, 2
        mov     si, boot
.boot:  call    io
        jc      wrerr

        mov     dx, msg_done
        call    puts
        mov     ah, 52h                 ; the drive of FMHD.SYS
        int     21h
        lds     bx, [es:bx]
        mov     cx, 26
.d:     cmp     bx, -1
        je      .nodrv
        les     di, [bx + 13h]
        cmp     word [es:di + 0Bh], 'FM'
        jne     .dn
        cmp     word [es:di + 0Dh], 'HD'
        je      .drv
.dn:    lds     bx, [bx + 19h]
        loop    .d
.nodrv: push    cs
        pop     ds
        mov     dx, msg_sys
        jmp     short quit
.drv:   mov     al, [bx]
        mov     byte [es:di + 11h], 1   ; the DOS reads the new BPB
        push    cs
        pop     ds
        mov     [msg_drv], al
        add     byte [msg_drv], 'A'
        mov     dx, msg_drv
        jmp     short quit

usage:  mov     dx, msg_use
quit:   call    puts
        mov     ax, 4C00h
        int     21h
rderr:  mov     dx, msg_rd
        jmp     short err
wrerr:  mov     dx, msg_wr
err:    call    puts
        mov     ax, 4C01h
        int     21h

; FAT head at the sector AX
fat:    mov     cx, 1
        mov     si, zbuf

; hd_op CX sectors at the sector AX, the buffer DS:SI; CF = failed
io:     mov     [hd_lba], ax
        mov     word [hd_lba + 2], 0
        mov     [hd_n], cx
        mov     ax, cs
        mov     cl, 4
        rol     ax, cl
        mov     dl, al
        and     dl, 15
        and     al, 0F0h
        add     ax, si
        adc     dl, 0
        mov     [hd_pa], ax
        mov     [hd_pb], dl
        call    hd_rw
        push    cs
        pop     es
        ret

puts:   mov     ah, 9
        int     21h
        ret
putc:   mov     dl, al
        mov     ah, 2
        int     21h
        ret
putn:   mov     bx, 10
        xor     cx, cx
.a:     xor     dx, dx
        div     bx
        push    dx
        inc     cx
        or      ax, ax
        jnz     .a
.b:     pop     ax
        add     al, '0'
        call    putc
        loop    .b
        ret

%include "src/fmmdc.inc"
        HD_BNCINIT

%macro TYPE 7
        db      %1, %2, %3
        dw      %4
        db      %5
        dw      %6
        db      %7
%endmacro
TYPELEN equ     14
types:  TYPE    04h, 'M2231B', 4, 20096, 8, 24, '0'         ; '0' = the volume of MS-DOS 2.11 for the FM-11
        TYPE    08h, 'M2230B', 2, 10064, 4, 8, '2'
        TYPE    05h, 'M2232B', 6, 30144, 8, 24, '0'
        TYPE    09h, 'M2233B', 4, 40320, 16, 24, '0'
        TYPE    0Ah, 'M2234B', 6, 60480, 16, 24, '0'
        TYPE    0Ch, 'M2235B', 8, 40304, 4, 40, '6'
        TYPE    14h, 'M2241B', 4, 47792, 4, 47, '6'
        TYPE    15h, 'M2242B', 7, 65535, 4, 64, '6'
        TYPE    16h, 'M2243B', 11, 65535, 4, 64, '6'
NTYPES  equ     ($ - types) / TYPELEN

ty:     times 7 db 0
ty_hd:  db      0
ty_tot: dw      0
ty_spc: db      0
ty_fat: dw      0
ty_bits: db     0

f_fmt:  db      0
line:   db      16, 0
        times 17 db 0
word_fmt: db    'FORMAT'

oboot:  jmp     short .x
        times 8 db 0
        dw      32, 0, 0
.x:     cli
.h:     hlt
        jmp     short .h
        times 256 - ($ - oboot) db 0

boot:   jmp     short .x
        nop
        db      'FM-11   '
        dw      512
        db      8
        dw      1
        db      2
        dw      512, 0
        db      0F8h
        dw      0, 16, 0
        dd      16, 0
        db      80h, 0, 29h
        dd      0
        db      'NO NAME    '
        db      'FAT12   '
.x:     cli
.h:     hlt
        jmp     short .h
        times 510 - ($ - boot) db 0
        dw      0AA55h

msg_use:  db    'FMHDFMT: makes a DOS volume on the FM-11 hard disk (for FMHD.SYS)', 13, 10
          db    '  FMHDFMT      shows the hard disk', 13, 10
          db    '  FMHDFMT /F   formats it: ALL DATA ON THE DISK IS LOST', 13, 10, '$'
msg_none: db    'No hard disk', 13, 10, '$'
msg_type: db    'Unknown type of hard disk', 13, 10, '$'
msg_disk: db    'Hard disk 0: $'
msg_vol:  db    ', the volume for DOS: $'
msg_kb:   db    ' KB', 13, 10, '$'
msg_dos:  db    'The disk has a DOS volume now.', 13, 10, '$'
msg_other: db   'The disk has data of another system now.', 13, 10, '$'
msg_empty: db   'No data was found at the start of the disk.', 13, 10, '$'
msg_how:  db    'FMHDFMT /F formats it.', 13, 10, '$'
msg_ask:  db    13, 10, 'ALL DATA ON THE HARD DISK WILL BE LOST.', 13, 10
          db    'Type FORMAT and press RETURN to go on: $'
msg_no:   db    'Not formatted.'
msg_nl:   db    13, 10, '$'
msg_done: db    'Formatted.', 13, 10, '$'
msg_drv:  db    'A: is ready.', 13, 10, '$'
msg_sys:  db    'Put DEVICE=FMHD.SYS into CONFIG.SYS and start the DOS again.', 13, 10, '$'
msg_rd:   db    'The hard disk cannot be read.', 13, 10, '$'
msg_wr:   db    'The hard disk cannot be written. It is not formatted.', 13, 10, '$'

        section .bss
bbuf:   resb    511
zbuf:   resb    (ZN + 1) * 256
