; FMHDFMT.COM - formats an FM-11 hard disk (MDC, drives 0-3) for the DOS; /S: a boot disk of MS-DOS 4.0 or EDR-DOS
; The file is this program and then the first 33 sectors of a boot disk (mkfm11dos hdfmt puts them together); without them
; (the 2D disks) it makes only the volume of FMHD.SYS.

        bits    16
        cpu     8086
        org     100h

ZN      equ     16                      ; the 512-byte sectors of zbuf
VOL     equ     32                      ; the first 512-byte sector of the volume with the boot code
ROOTS   equ     32                      ; the sectors of the root directory (512 entries)
NBOOT   equ     VOL + 1                 ; the sectors after this program
FATMAX  equ     250                     ; the clusters of the system files: their FAT entries are in one sector

F_PATH  equ     0                       ; a system file: the path
F_DNAME equ     2                       ; the name and the attribute of the directory entry
F_SEG   equ     14                      ; the segment of its copy in the memory
F_SIZE  equ     16
F_SEC   equ     18                      ; its sectors
F_CLU   equ     20                      ; its clusters
F_TIME  equ     22
F_DATE  equ     24
F_START equ     26                      ; its first cluster
F_SIZEH equ     28                      ; the high word of F_SIZE
FLEN    equ     30

start:  jmp     short init
f_code: db      0                       ; 1 = the boot code follows this program (set by mkfm11dos)

init:   cld
        mov     si, 81h
.a:     lodsb
        cmp     al, ' '
        je      .a
        cmp     al, 9
        je      .a
        cmp     al, 13
        je      .go
        cmp     al, '/'
        je      .f
        cmp     al, '0'                 ; the drive
        jb      usage
        cmp     al, '3'
        ja      usage
        cmp     byte [f_drv], 0         ; once, one digit
        jne     usage
        cmp     byte [si], '0'
        jae     usage
        mov     [f_drv], al
        and     al, 3
        mov     [hd_drv], al
        jmp     .a
.f:     lodsb
        and     al, 0DFh
        cmp     al, 'S'
        jne     usage
        mov     byte [f_sys], 1
        jmp     .a
.go:    mov     bx, 1000h               ; this program keeps 64KB
        mov     ah, 4Ah
        int     21h
        mov     ax, bbuf
        call    bnc_init
        cmp     byte [f_drv], 0
        jne     one
        cmp     byte [f_sys], 0
        jne     usage

.l:     call    probe                   ; the list
        jc      .ln
        mov     byte [f_any], 1
        call    show
.ln:    inc     byte [hd_drv]
        cmp     byte [hd_drv], 4
        jb      .l
        cmp     byte [f_any], 0
        mov     dx, msg_none
        je      quit
        mov     dx, msg_nl
        call    puts
usage:  mov     dx, msg_use
        cmp     byte [f_code], 0
        jne     quit
        mov     dx, msg_use0
quit:   call    puts
        mov     ax, 4C00h
        int     21h

one:    mov     al, [f_sys]
        or      al, [hd_drv]
        jz      .c
        cmp     byte [f_code], 0
        je      usage
.c:     call    probe
        mov     dx, msg_none
        jc      quit
        call    show
        mov     [f_was], dx             ; what was on it
        cmp     byte [ty], 0
        je      quit0
        mov     al, [f_sys]             ; FMHD.SYS takes the hard disk 0 only: the others get the volume of the boot disk
        or      al, [hd_drv]
        mov     [f_new], al
        jz      .o
        call    plan
        mov     ax, [tot]
        jmp     short .k
.o:     mov     ax, [ty_tot]
        cmp     byte [ty_bits], '0'
        jne     .k
        shr     ax, 1
.k:     shr     ax, 1
        push    ax
        mov     dx, msg_vol
        call    puts
        pop     ax
        call    putn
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
.w:     lodsb
        and     al, 0DFh
        scasb
        jne     quit
        loop    .w
        cmp     byte [f_new], 0
        jne     fnew

; ---- the volume of FMHD.SYS
        mov     ah, 0Dh
        int     21h
        mov     byte [hd_op], 23h
        call    zero
        mov     bx, [ty_fat]            ; the boot sector, the FATs, the root directory: zeros
        shl     bx, 1
        add     bx, 33
        shl     bx, 1
        mov     ax, HDVOL
        cmp     byte [ty_bits], '0'
        jne     .z0
        mov     bx, 8 + 24 * 2 + 64
        xor     ax, ax
        jmp     short .z
.z0:    push    ax                      ; no partition table of a boot disk stays
        push    bx
        xor     ax, ax
        mov     cx, 2
        mov     si, zbuf
        call    io
        pop     bx
        pop     ax
        jc      wrerr
.z:     mov     cx, ZN * 2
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
        mov     di, boot + 27h
        call    serial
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
        jmp     quit
.drv:   mov     al, [bx]
        mov     byte [es:di + 11h], 1   ; the DOS reads the new BPB
        push    cs
        pop     ds
        mov     [msg_drv], al
        add     byte [msg_drv], 'A'
        mov     dx, msg_drv
        cmp     word [f_was], msg_dos   ; the DOS still has its old drive
        jne     .q
        mov     dx, msg_next
.q:     jmp     quit

; FAT head at the sector AX
fat:    mov     cx, 1
        mov     si, zbuf
        jmp     io

; ---- the volume with the boot code
fnew:   mov     si, files               ; the system files: to the memory
        xor     bp, bp                  ; their clusters
        cmp     byte [f_sys], 0
        je      .nl
.ld:    call    load
        add     bp, [si + F_CLU]
        add     si, FLEN
        cmp     si, files_end
        jb      .ld
        mov     dx, msg_big
        cmp     bp, FATMAX
        ja      fail
.nl:    mov     ah, 0Dh
        int     21h

        call    zero                    ; the FATs and the root directory: zeros
        mov     ax, [spf]
        shl     ax, 1
        add     ax, ROOTS
        mov     [left], ax
        mov     word [pos], VOL + 1
.z:     mov     cx, ZN
        cmp     cx, [left]
        jbe     .z1
        mov     cx, [left]
.z1:    mov     [cnt], cx
        mov     ax, [pos]
        mov     bx, cs
        mov     si, zbuf
        call    wr
        mov     ax, [cnt]
        add     [pos], ax
        sub     [left], ax
        jnz     .z

        mov     word [zbuf], 0FFF8h     ; the FAT entries of the files, one after the other from the cluster 2
        mov     byte [zbuf + 2], 0FFh
        cmp     byte [f_sys], 0
        je      .nf
        mov     ax, 2
        mov     si, files
.fl:    mov     [si + F_START], ax
        mov     cx, [si + F_CLU]
.fc:    mov     dx, ax
        inc     dx
        cmp     cx, 1
        jne     .fn
        mov     dx, 0FFFFh
.fn:    push    cx
        call    setfat
        pop     cx
        inc     ax
        loop    .fc
        add     si, FLEN
        cmp     si, files_end
        jb      .fl
.nf:    mov     ax, VOL + 1
        call    wr1
        mov     ax, [spf]
        add     ax, VOL + 1
        call    wr1
        cmp     byte [f_sys], 0
        je      .nd

        call    zero                    ; the root directory
        mov     di, zbuf
        mov     si, files
.r:     push    si
        add     si, F_DNAME
        mov     cx, 12
        rep     movsb
        pop     si
        add     di, 10
        mov     ax, [si + F_TIME]
        stosw
        mov     ax, [si + F_DATE]
        stosw
        mov     ax, [si + F_START]
        stosw
        mov     ax, [si + F_SIZE]
        stosw
        mov     ax, [si + F_SIZEH]
        stosw
        add     si, FLEN
        cmp     si, files_end
        jb      .r
        mov     ax, [root0]
        call    wr1

        mov     si, files               ; the files
.d:     mov     [pos], si
        mov     ax, [si + F_START]
        dec     ax
        dec     ax
        mul     word [spc]
        add     ax, [data0]
        mov     cx, [si + F_SEC]
        mov     bx, [si + F_SEG]
        xor     si, si
        call    wr
        mov     si, [pos]
        add     si, FLEN
        cmp     si, files_end
        jb      .d

.nd:    mov     al, [spc]               ; the boot sector of the volume
        mov     [bs + 0Dh], al
        mov     ax, [tot]
        mov     [bs + 13h], ax
        mov     ax, [spf]
        mov     [bs + 16h], ax
        mov     di, bs + 27h
        call    serial
        mov     di, blob + 1BEh         ; the partition table: one partition, the volume
        mov     ax, 0180h               ; active, the head 1
        stosw
        mov     ax, 0001h               ; the sector 1 of the cylinder 0
        stosw
        mov     ax, 0301h               ; FAT12, to the head 3
        stosw
        mov     ax, [ty_cyl]
        dec     ax                      ; of the last cylinder, the sector 32
        mov     cl, 6
        shl     ah, cl
        or      ah, 32
        xchg    al, ah
        stosw
        mov     ax, VOL
        stosw
        xor     ax, ax
        stosw
        mov     ax, [tot]
        stosw
        xor     ax, ax
        stosw
        mov     cx, 24
        rep     stosw
        mov     ax, 1                   ; the shim and the boot sector, then the first sector with the partition table
        mov     cx, NBOOT - 1
        mov     bx, cs
        mov     si, blob + 512
        call    wr
        xor     ax, ax
        mov     cx, 1
        mov     bx, cs
        mov     si, blob
        call    wr
        mov     dx, msg_done
        call    puts
        mov     dx, msg_boot
        cmp     byte [f_sys], 0
        jne     .q
        mov     dx, msg_next
.q:     jmp     quit

quit0:  mov     ax, 4C00h
        int     21h
wrerr:  mov     dx, msg_wr
fail:   push    cs
        pop     ds
        call    puts
        mov     ax, 4C01h
        int     21h

; the drive hd_drv: its entry of types -> ty (a type 0 = unknown); CF = none
probe:  mov     al, [hd_drv]
        shr     al, 1
        or      al, 20h
        mov     dx, MDCS
        out     dx, al
        mov     dl, MDCC & 255
        in      al, dx
        shl     al, 1                   ; the MDC of the pair is ready?
        cmc
        jc      .x
        mov     byte [hd_tmo], 1
        call    hd_mode
        jc      .x
        mov     word [hd_parm], 0
        mov     al, 14h                 ; the type of the drive
        mov     cx, 2
        call    hd_cmd
        jc      .x
        mov     al, [hd_res + 4]
        mov     si, types
.t:     cmp     byte [si], 0
        je      .c
        cmp     al, [si]
        je      .c
        add     si, TYPELEN
        jmp     .t
.c:     mov     di, ty
        mov     cx, TYPELEN
        rep     movsb
        clc
.x:     mov     byte [hd_tmo], 16
        ret

; a line about the drive: the number, the type, the size, what is on it
show:   mov     al, [hd_drv]
        add     al, '0'
        mov     [c_drv], al
        mov     [c_drv2], al
        mov     dx, msg_disk
        call    puts
        cmp     byte [ty], 0
        mov     dx, msg_type
        je      puts
        mov     si, ty_name
        mov     cx, 6
.n:     lodsb
        call    putc
        loop    .n
        mov     dx, msg_sep
        call    puts
        mov     al, [ty_mb]
        cmp     al, 10
        jae     .m
        push    ax
        mov     al, ' '
        call    putc
        pop     ax
.m:     mov     ah, 0
        call    putn
        mov     dx, msg_mb
        call    puts
        mov     byte [hd_op], 22h
        xor     ax, ax
        mov     cx, HDVOL + 1
        mov     si, zbuf
        call    io
        mov     dx, msg_rd
        jc      .w
        mov     dx, msg_dos
        cmp     word [zbuf + 1FEh], 0AA55h      ; the partition table of the boot disk
        jne     .fm
        cmp     byte [zbuf + 1C2h], 1
        jne     .fm
        cmp     word [zbuf + 1C6h], VOL
        je      .w
.fm:    mov     dx, msg_fmhd
        mov     si, zbuf + HDVOL * 256 + 0Bh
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
        mov     cx, (HDVOL + 1) * 128
        xor     ax, ax
        repe    scasw
        jne     .w
        mov     dx, msg_empty
.w:     jmp     puts

; the volume with the boot code: tot, spc, spf, root0, data0 from ty_cyl
plan:   mov     ax, [ty_cyl]
        cmp     ax, 511                 ; a volume has up to 65535 sectors
        jbe     .cy
        mov     ax, 511
.cy:    mov     [ty_cyl], ax
        mov     cl, 7
        shl     ax, cl
        sub     ax, VOL
        mov     [tot], ax
        cmp     ax, 32700               ; FAT12 has up to 4084 clusters: of 8 sectors, or of 16
        jb      .s
        mov     word [spc], 16
.s:     inc     word [spf]              ; the sectors of a FAT
        mov     ax, [tot]
        sub     ax, 1 + ROOTS
        sub     ax, [spf]
        sub     ax, [spf]
        xor     dx, dx
        div     word [spc]
        inc     ax
        inc     ax                      ; the entries of the FAT, 12 bits each
        mov     bx, ax
        shl     ax, 1
        add     ax, bx
        inc     ax
        shr     ax, 1
        add     ax, 511
        mov     cl, 9
        shr     ax, cl
        cmp     ax, [spf]
        ja      .s
        mov     ax, [spf]
        shl     ax, 1
        add     ax, VOL + 1
        mov     [root0], ax
        add     ax, ROOTS
        mov     [data0], ax
        ret

; the serial number at DI, from the date and the time
serial: mov     ah, 2Ch
        int     21h
        mov     [di], dx
        mov     [di + 2], cx
        mov     ah, 2Ah
        int     21h
        add     [di], cx
        add     [di + 2], dx
        ret

; the file at SI: into a block of the memory, its sectors and clusters
load:   mov     dx, [si + F_PATH]
        mov     ax, 3D00h
        int     21h
        mov     dx, msg_file
        jc      fail
        mov     bx, ax
        mov     ax, 4202h
        xor     cx, cx
        xor     dx, dx
        int     21h
        mov     [si + F_SIZE], ax
        mov     [si + F_SIZEH], dx
        mov     [rem], ax
        mov     [rem + 2], dx
        mov     cx, dx
        cmp     cx, 2
        mov     dx, msg_big
        jae     fail
        or      cx, ax
        mov     dx, msg_file
        jz      fail
        mov     dx, [si + F_SIZEH]
        add     ax, 511
        adc     dx, 0
        mov     cx, 512
        div     cx
        mov     [si + F_SEC], ax
        mov     [left], ax
        add     ax, [spc]
        dec     ax
        xor     dx, dx
        div     word [spc]
        mov     [si + F_CLU], ax
        mov     ax, 4200h
        xor     cx, cx
        xor     dx, dx
        int     21h
        mov     ax, 5700h
        int     21h
        mov     [si + F_TIME], cx
        mov     [si + F_DATE], dx
        push    bx
        mov     bx, [si + F_SEC]
        mov     cl, 5
        shl     bx, cl
        mov     ah, 48h
        int     21h
        pop     bx
        mov     dx, msg_mem
        jc      fail
        mov     [si + F_SEG], ax
        mov     [pos], ax
.rd:    mov     cx, 64                  ; up to 32KB at a time
        cmp     cx, [left]
        jbe     .rn
        mov     cx, [left]
.rn:    sub     [left], cx
        mov     ch, cl
        mov     cl, 0
        push    cx
        mov     es, [pos]
        xor     di, di
        xor     ax, ax
        rep     stosw
        pop     cx
        shl     cx, 1
        push    ds
        mov     ds, [pos]
        xor     dx, dx
        mov     ah, 3Fh
        int     21h
        pop     ds
        push    cs
        pop     es
        mov     dx, msg_file
        jc      fail
        sub     [rem], ax
        sbb     word [rem + 2], 0
        add     word [pos], 800h
        cmp     word [left], 0
        jne     .rd
        mov     ax, [rem]
        or      ax, [rem + 2]
        jnz     fail
        mov     ah, 3Eh
        int     21h
        ret

; the FAT entry AX (in zbuf) = DX
setfat: push    bx
        mov     bx, ax
        shr     bx, 1
        add     bx, ax
        test    al, 1
        jz      .e
        mov     cl, 4
        shl     dx, cl
        jmp     short .o
.e:     and     dx, 0FFFh
.o:     or      [zbuf + bx], dx
        pop     bx
        ret

zero:   mov     di, zbuf
        mov     cx, ZN * 256
        xor     ax, ax
        rep     stosw
        ret

; the first sector of zbuf to the sector AX
wr1:    mov     cx, 1
        mov     bx, cs
        mov     si, zbuf

; CX 512-byte sectors from BX:SI to the sector AX of the disk
wr:     mov     byte [hd_op], 23h
        shl     cx, 1
        xor     dx, dx
        shl     ax, 1
        rcl     dx, 1
        call    xfer
        jc      .e
        ret
.e:     jmp     wrerr

; hd_op CX 256-byte sectors at the sector AX, the buffer DS:SI; CF = failed
io:     xor     dx, dx
        mov     bx, cs

; the same at the sector DX:AX, the buffer BX:SI
xfer:   mov     [hd_n], cx
        mov     [hd_lba], ax
        mov     [hd_lba + 2], dx
        mov     ax, bx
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

%define HD_DRIVES
%include "src/fmmdc.inc"
        HD_BNCINIT

; type (the command 14h), name, cylinders of 4 x 32 x 512 bytes (as fmhdinit.asm), MB;
; the volume of FMHD.SYS: heads, sectors, sectors a cluster, sectors a FAT, '0' = of MS-DOS 2.11 for the FM-11, '2' '6' = FAT12 FAT16
%macro TYPE 9
        db      %1, %2
        dw      %3
        db      %4, %5
        dw      %6
        db      %7
        dw      %8
        db      %9
%endmacro
TYPELEN equ     17
types:  TYPE    04h, 'M2231B', 78, 5, 4, 20096, 8, 24, '0'
        TYPE    08h, 'M2230B', 78, 5, 2, 10064, 4, 8, '2'
        TYPE    05h, 'M2232B', 117, 8, 6, 30144, 8, 24, '0'
        TYPE    09h, 'M2233B', 157, 10, 4, 40320, 16, 24, '0'
        TYPE    0Ah, 'M2234B', 236, 15, 6, 60480, 16, 24, '0'
        TYPE    0Ch, 'M2235B', 315, 21, 8, 40304, 4, 40, '6'
        TYPE    14h, 'M2241B', 373, 24, 4, 47792, 4, 47, '6'
        TYPE    15h, 'M2242B', 653, 43, 7, 65535, 4, 64, '6'
        TYPE    16h, 'M2243B', 1024, 67, 11, 65535, 4, 64, '6'
        times TYPELEN db 0

ty:     db      0                       ; the entry of the drive
ty_name: times 6 db 0
ty_cyl: dw      0
ty_mb:  db      0
ty_hd:  db      0
ty_tot: dw      0
ty_spc: db      0
ty_fat: dw      0
ty_bits: db     0

%macro SFILE 3
        dw      %1
        db      %2, %3
        times 8 dw 0
%endmacro
files:  SFILE   p_io, 'IO      SYS', 27h
        SFILE   p_dos, 'MSDOS   SYS', 27h
        SFILE   p_cmd, 'COMMAND COM', 20h
files_end:
p_io:   db      '\IO.SYS', 0
p_dos:  db      '\MSDOS.SYS', 0
p_cmd:  db      '\COMMAND.COM', 0

tot:    dw      0                       ; the sectors of the volume with the boot code
spc:    dw      8
spf:    dw      0
root0:  dw      0                       ; the first sector of the root directory, of the data
data0:  dw      0
pos:    dw      0
left:   dw      0
cnt:    dw      0
rem:    dd      0
f_drv:  db      0                       ; the digit of the drive
f_sys:  db      0                       ; /S
f_new:  db      0                       ; 0 = the volume of FMHD.SYS
f_any:  db      0
f_was:  dw      0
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

msg_use:  db    'FMHDFMT           lists the hard disks', 13, 10
          db    'FMHDFMT n         formats the hard disk n (0-3): ALL DATA ON IT IS LOST', 13, 10
          db    'FMHDFMT n /S      and makes it a boot disk: copies IO.SYS, MSDOS.SYS and', 13, 10
          db    '                  COMMAND.COM of the current drive', 13, 10, '$'
msg_use0: db    'FMHDFMT       lists the hard disks', 13, 10
          db    'FMHDFMT 0     formats the hard disk 0 for FMHD.SYS: ALL DATA ON IT IS LOST', 13, 10, '$'
msg_none: db    'No hard disk', 13, 10, '$'
msg_disk: db    'Hard disk '
c_drv:    db    '0: $'
msg_type: db    'unknown type', 13, 10, '$'
msg_sep:  db    ' $'
msg_mb:   db    ' MB, $'
msg_dos:  db    'has a DOS volume', 13, 10, '$'
msg_fmhd: db    'has a DOS volume for FMHD.SYS', 13, 10, '$'
msg_other: db   'has data of another system', 13, 10, '$'
msg_empty: db   'has no data at its start', 13, 10, '$'
msg_rd:   db    'cannot be read', 13, 10, '$'
msg_vol:  db    'The new volume for DOS: $'
msg_ask:  db    ' KB', 13, 10, 13, 10, 'ALL DATA ON THE HARD DISK '
c_drv2:   db    '0 WILL BE LOST.', 13, 10
          db    'Type FORMAT and press RETURN to go on: $'
msg_no:   db    'Not formatted.'
msg_nl:   db    13, 10, '$'
msg_file: db    'IO.SYS, MSDOS.SYS or COMMAND.COM cannot be read from the root of the current', 13, 10
          db    'drive. The hard disk is not changed.', 13, 10, '$'
msg_big:  db    'The system files are too large. The hard disk is not changed.', 13, 10, '$'
msg_mem:  db    'Not enough memory. The hard disk is not changed.', 13, 10, '$'
msg_wr:   db    'The hard disk cannot be written. It is not formatted.', 13, 10, '$'
msg_done: db    'Formatted.', 13, 10, '$'
msg_drv:  db    'A: is ready.', 13, 10, '$'
msg_sys:  db    'Put DEVICE=FMHD.SYS into CONFIG.SYS and start the DOS again.', 13, 10, '$'
msg_boot: db    'It is a boot disk now. Start the FM-11 again.', 13, 10, '$'
msg_next: db    'Start the FM-11 again to use it.', 13, 10, '$'

        align   2
blob:                                   ; the first NBOOT sectors of a boot disk follow
bs      equ     blob + VOL * 512        ; the boot sector of the volume
bbuf    equ     blob + NBOOT * 512
zbuf    equ     bbuf + 512              ; ZN * 512 bytes, HDVOL + 1 sectors of 256 bytes in show
