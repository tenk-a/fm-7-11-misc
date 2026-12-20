; FMHD.SYS - DOS block driver for the FM-11 hard disk (MDC, drive 0): one FAT volume

        bits    16
        cpu     8086
        org     0

        dd      -1
        dw      40h                     ; a block device with the generic IOCTL, no 32-bit sectors, not removable
        dw      strategy
        dw      interrupt
        db      1, 'FMHD', 0, 0         ; FMHDFMT looks for the name
chg:    db      0                       ; FMHDFMT sets it: the next media check says "changed"

rh:     dw      0, 0

strategy:
        mov     [cs:rh], bx
        mov     [cs:rh + 2], es
        retf

interrupt:
        push    ax
        push    bx
        push    cx
        push    dx
        push    si
        push    di
        push    bp
        push    ds
        push    es
        cld
        push    cs
        pop     ds
        les     bx, [rh]
        mov     al, [es:bx + 2]
        mov     dl, 22h
        cmp     al, 4
        je      cmd_rw
        inc     dx
        cmp     al, 8
        je      cmd_rw
        cmp     al, 9
        je      cmd_rw
        cmp     al, 1
        je      cmd_media
        cmp     al, 2
        je      cmd_bpb
        cmp     al, 13h
        je      cmd_ioctl
        or      al, al
        jnz     unk
        jmp     cmd_init
unk:    mov     ax, 8103h
        jmp     short done
cmd_media:
        mov     al, 1
        cmp     [chg], al
        jne     .s
        mov     byte [chg], 0
        mov     al, 0FFh
.s:     mov     [es:bx + 0Eh], al
        jmp     short ok
cmd_bpb:
        call    rd_bpb
        les     bx, [rh]
        mov     word [es:bx + 12h], bpb
        mov     [es:bx + 14h], cs
ok:     mov     ax, 0100h
done:   les     bx, [rh]
        mov     [es:bx + 3], ax
        pop     es
        pop     ds
        pop     bp
        pop     di
        pop     si
        pop     dx
        pop     cx
        pop     bx
        pop     ax
        retf

cmd_ioctl:
        cmp     word [es:bx + 0Dh], 6008h       ; get the device parameters (CHKDSK)
        jne     unk
        les     di, [es:bx + 13h]
        inc     di
        mov     al, 5
        stosb
        mov     ax, 1
        stosw
        dec     ax
        stosw
        stosb
        mov     si, bpb
        mov     cx, 25
        rep     movsb
        jmp     short ok

cmd_rw: mov     [hd_op], dl
        mov     cx, [es:bx + 12h]
        mov     ax, [es:bx + 14h]
        xor     dx, dx
        cmp     byte [sh], 0
        je      .s
        shl     ax, 1
        rcl     dx, 1
        shl     cx, 1
.s:     add     ax, [vol]
        adc     dx, 0
        mov     [hd_lba], ax
        mov     [hd_lba + 2], dx
        mov     [hd_n], cx
        les     di, [es:bx + 0Eh]
        mov     ax, es
        mov     cl, 4
        rol     ax, cl
        mov     dl, al
        and     dl, 15
        and     al, 0F0h
        add     ax, di
        adc     dl, 0
        mov     [hd_pa], ax
        mov     [hd_pb], dl
        call    hd_rw
        jnc     ok
        les     bx, [rh]
        mov     ax, [hd_n]
        cmp     byte [sh], 0
        je      .l
        inc     ax
        shr     ax, 1
.l:     sub     [es:bx + 12h], ax
        mov     ax, 8102h               ; not ready
        cmp     byte [hd_res + 2], 2
        je      done
        mov     al, 0Bh                 ; read fault
        cmp     byte [hd_op], 22h
        je      done
        dec     ax                      ; write fault
        jmp     done

; the BPB of the volume -> bpb; CF = none (bpb stays)
rd_bpb: mov     ax, HDVOL
        call    rd_sec
        jc      .r
        add     si, 0Bh
        cmp     byte [si], 0            ; 256 or 512 bytes a sector
        jne     .old
        mov     al, [si + 1]
        dec     ax
        cmp     al, 1
        ja      .old
        cmp     byte [si + 0Ah], 0F8h
        jne     .old
        cmp     word [si + 8], 0
        je      .old
        mov     dx, HDVOL
.set:   mov     [sh], al
        mov     [vol], dx
        push    cs
        pop     es
        mov     di, bpb
        mov     cx, 25
        rep     movsb
        clc
.r:     ret
.old:   xor     ax, ax                  ; the volume of MS-DOS 2.11 for the FM-11: from the sector 0, no BPB on the disk
        call    rd_sec
        jc      .r
        cmp     byte [si], 0EBh
        jne     .bad
        mov     ax, [si + 8]
        or      ax, [si + 0Eh]
        jnz     .bad
        cmp     word [si + 0Ah], 32
        jne     .bad
        mov     al, 8
        call    rd_sec
        jc      .r
        cmp     byte [si], 0F8h
        jne     .bad
        mov     si, obpb
        cmp     byte [si + 2], 0
        je      .bad
        xor     ax, ax
        xor     dx, dx
        jmp     short .set
.bad:   stc
        ret

; the sector AX -> the bounce buffer, SI = its offset; CF = failed
rd_sec: mov     [hd_lba], ax
        mov     word [hd_lba + 2], 0
        mov     byte [hd_op], 22h
        mov     word [hd_n], 1
        mov     ax, [b_pa]
        mov     [hd_pa], ax
        mov     al, [b_pb]
        mov     [hd_pb], al
        call    hd_rw
        mov     si, [b_off]
        ret

%include "src/fmmdc.inc"

sh:     db      1
vol:    dw      HDVOL
bpbptr: dw      bpb
bpb:    dw      512
        db      8
        dw      1
        db      2
        dw      512, 20144
        db      0F8h
        dw      8, 16, 4
        dd      16, 0
obpb:   dw      256                     ; MS-DOS 2.11
        db      0                       ; 0 = not for this type of drive
        dw      8
        db      2
        dw      512, 0
        db      0F8h
        dw      24, 32, 0
        dd      0, 0

bounce: times 511 db 0

; ---- not resident
        HD_BNCINIT

cmd_init:
        mov     dx, msg_hello
        mov     ah, 9
        int     21h
        mov     ax, bounce
        call    bnc_init
        mov     byte [hd_tmo], 1
        call    hd_mode
        mov     byte [hd_tmo], 16
        jc      .none
        mov     word [hd_parm], 0
        mov     al, 14h                 ; the type of the drive
        mov     cx, 2
        call    hd_cmd
        jc      .none
        mov     al, [hd_res + 4]
        mov     si, otypes
        mov     cx, 4
.t:     cmp     al, [si]
        je      .tf
        add     si, 5
        loop    .t
        jmp     short .tn
.tf:    mov     al, [si + 1]
        mov     [obpb + 2], al
        mov     al, [si + 2]
        mov     [obpb + 0Fh], al
        mov     ax, [si + 3]
        mov     [obpb + 8], ax
.tn:    call    rd_bpb
        jnc     .inst
        mov     dx, msg_blank
        mov     ah, 9
        int     21h
.inst:  les     bx, [rh]
        mov     byte [es:bx + 0Dh], 1
        mov     ax, [b_off]
        add     ax, 256
        mov     [es:bx + 0Eh], ax
        mov     al, [es:bx + 16h]
        add     al, 'A'
        mov     [msg_drive], al
        mov     dx, msg_drive
        jmp     short .end
.none:  les     bx, [rh]
        mov     byte [es:bx + 0Dh], 0
        mov     word [es:bx + 0Eh], 0
        mov     dx, msg_none
.end:   mov     [es:bx + 10h], cs
        mov     word [es:bx + 12h], bpbptr
        mov     [es:bx + 14h], cs
        mov     ah, 9
        int     21h
        jmp     ok

otypes: db      04h, 8, 4               ; type, sectors a cluster, heads, sectors
        dw      20096
        db      05h, 8, 6
        dw      30144
        db      09h, 16, 4
        dw      40320
        db      0Ah, 16, 6
        dw      60480

msg_hello: db   'FMHD: hard disk', 13, 10, '$'
msg_drive: db   'A: is the hard disk', 13, 10, '$'
msg_blank: db   'FMHD: the disk has no DOS volume (format it with FMHDFMT)', 13, 10, '$'
msg_none: db    'FMHD: no hard disk', 13, 10, '$'
