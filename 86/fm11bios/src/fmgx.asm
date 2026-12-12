; FMGX.COM - the XT text screen drawn on the FM-11 graphic screen (resident, the hook of INT 10h AH=0F7h); CP437, AX, DOS/V
        bits 16
        cpu 8086
        org 100h
SUBCTL  equ     0FD05h
SHRAM   equ     0FC80h
MAXRUN  equ     54
NOCUR   equ     0FFFFh
LIM     equ     bdat + 112

start:  jmp     install

; ---- the tick (far, from tickfl of the shim: DS = the shim, AX DX free)
gx_tick:
        cmp     byte [cs:busy], 0
        jne     .r0
        cmp     byte [cs:fmoff], 0
        jne     .r0
        cmp     byte [cs:in10], 0
        je      .go
        inc     byte [cs:skip]
        cmp     byte [cs:skip], 6
        jb      .r0
.go:    mov     byte [cs:skip], 0
        push    bx
        mov     bx, [cs:sbofs]
        cmp     byte [bx], 0
        jne     .r1
        inc     byte [bx]
        inc     byte [cs:busy]
        push    cx
        push    si
        push    di
        push    bp
        push    ds
        push    es
        sti
        cld
        call    update
        cli
        pop     es
        pop     ds
        pop     bp
        pop     di
        pop     si
        pop     cx
        dec     byte [cs:busy]
        mov     bx, [cs:sbofs]
        dec     byte [bx]
.r1:    pop     bx
.r0:    retf

; ---- INT 10h: in10 while it runs (a tick then waits: the text VRAM may be half scrolled); AH=0F3h (the text mode) starts the screen anew
gx_i10: mov     word [cs:twait], 1
        cmp     ah, 0F3h
        je      .md
        inc     byte [cs:in10]
        pushf
        call    far [cs:old10]
        dec     byte [cs:in10]
        iret
.md:    inc     byte [cs:busy]
        inc     byte [cs:in10]
        call    premode
        pushf
        call    far [cs:old10]
        call    remode
        dec     byte [cs:in10]
        dec     byte [cs:busy]
        iret

; before a mode change: the graphic screen cleared, the display offset 0 (the FM mode of the shim expects it)
premode:
        cmp     byte [cs:fmoff], 0
        jne     .x
        push    ax
        push    cx
        push    si
        push    di
        push    es
        push    cs
        pop     es
        mov     di, bdat
        mov     ax, 0004h
        stosw
        call    sendblk
        pop     es
        pop     di
        pop     si
        pop     cx
        pop     ax
.x:     ret

; after a mode change: the FM mode stops the drawing; the text VRAM modes load the routine again and draw the whole screen
remode: push    ax
        push    bx
        push    cx
        push    dx
        push    si
        push    di
        push    bp
        push    ds
        push    es
        push    cs
        pop     ds
        push    cs
        pop     es
        mov     ah, 0F4h
        pushf
        call    far [old10]
        mov     byte [fmoff], 1
        test    al, 8
        jnz     .x
        call    setmode
        mov     di, shadow
        mov     cx, 2000
        mov     ax, 0FFFFh
        cld
        rep stosw
        mov     word [curd], NOCUR
        call    reinit
        jc      .x
        mov     byte [fmoff], 0
.x:     pop     es
        pop     ds
        pop     bp
        pop     di
        pop     si
        pop     dx
        pop     cx
        pop     bx
        pop     ax
        ret

; AL = the text mode -> sj, vseg (DS = CS)
setmode:
        and     al, 2
        shr     al, 1
        mov     [sj], al
        push    es
        mov     ah, 0FEh
        xor     di, di
        pushf
        call    far [old10]
        mov     [vseg], es
        pop     es
        ret

; the routine to the sub CPU, the bank of the gaiji, the cursor rasters, the screen cleared; only the graphic screen shown (DS = ES = CS): CF = no answer
reinit: call    ldeng
        jc      .r
        mov     di, bdat
        mov     al, [sj]
        mov     cl, 4
        shl     al, cl
        mov     ah, al
        mov     al, 6
        stosw
        mov     al, 3
        stosb
        mov     ax, 0F0Eh
        stosw
        mov     ax, 0004h
        stosw
        call    sendblk
        jc      .r
        mov     word [cshape], 0F0Eh
        mov     dx, 0FD98h
        xor     al, al
.pal:   out     dx, al
        inc     dx
        inc     al
        cmp     al, 8
        jb      .pal
        mov     dx, 0FDA0h
        mov     al, 0Ch
        out     dx, al
        clc
.r:     ret

; ---- the screen: DS = the text VRAM, ES = CS
update: push    cs
        pop     es
        mov     ds, [cs:vseg]
        inc     byte [cs:blink]
        dec     byte [cs:twait]
        jnz     .cur
        xor     si, si
        mov     di, shadow
        mov     cx, 2000
        repe cmpsw
        jne     .act
        mov     al, [cs:tidle]
        cmp     al, 3
        jae     .w
        inc     ax
        mov     [cs:tidle], al
.w:     inc     ax
        mov     [cs:twait], al
        jmp     short .cur
.act:   mov     word [cs:twait], 1
        cmp     cx, 2000 - 80
        jb      .go
        call    scroll
        jc      .x
        mov     si, 2
.go:    sub     si, 2
.scan:  lea     di, [si + shadow]
        mov     cx, 4000
        sub     cx, si
        shr     cx, 1
        jz      .fl
        repe cmpsw
        je      .fl
        sub     si, 2
        cmp     byte [cs:sj], 0
        jne     .sj
        call    cprun
        jnc     .scan
        ret
.sj:    call    sjrow
        jnc     .scan
        ret
.fl:    call    eflush
        jc      .x
.cur:   call    cursor
.x:     ret

; SI = a cell that differs (CP437): the cells on while they differ go as one run; SI -> where the compare goes on
cprun:  mov     bp, si
        lea     di, [si + shadow]
        mov     cx, 4000
        sub     cx, si
        shr     cx, 1
        repne cmpsw
        mov     cx, si
        jne     .e
        sub     cx, 2
.e:     sub     cx, bp
        shr     cx, 1
        shr     bp, 1
        push    si
        call    emit
        pop     si
        ret

; BP = the first cell, CX = cells: op 01 n col row (c a)... into the block (sent when it is full), the shadow gets them;
; the cursor goes when it is in the run.  CF = no answer
emit:   mov     di, [cs:eptr]
.ag:    mov     ax, LIM - 4
        sub     ax, di
        jbe     .fu
        shr     ax, 1
        jnz     .ok
.fu:    mov     [cs:eptr], di
        call    eflush
        jc      .r
        mov     di, bdat
        mov     ax, MAXRUN
.ok:    cmp     ax, cx
        jbe     .n
        mov     ax, cx
.n:     sub     cx, ax
        push    cx
        xchg    cx, ax
        mov     ax, [cs:curd]
        sub     ax, bp
        cmp     ax, cx
        jae     .nc
        mov     word [cs:curd], NOCUR
.nc:    mov     ax, bp
        mov     dl, 80
        div     dl
        mov     dx, ax
        mov     al, 1
        mov     ah, cl
        stosw
        mov     ax, dx
        xchg    al, ah
        stosw
        mov     si, bp
        add     bp, cx
        shl     si, 1
        mov     bx, shadow - 2
.l:     lodsw
        mov     [es:bx + si], ax
        and     ah, 7Fh
        stosw
        loop    .l
        pop     cx
        or      cx, cx
        jnz     .ag
        mov     [cs:eptr], di
.r:     ret

; ---- Shift-JIS: SI = a cell that differs: its row, cell by cell; a cell goes when it or its pair state (single, lead, trail) changed.
; SI -> the next row; CF = no answer
sjrow:  mov     ax, si
        mov     dl, 160
        div     dl
        mov     [cs:erow], al
        mov     al, ah
        xor     ah, ah
        sub     si, ax
        mov     [cs:ebase], si
        push    ds
        push    cs
        pop     ds
        add     si, shadow
        mov     di, oflg
        call    pairs
        pop     ds
        mov     si, [cs:ebase]
        mov     di, nflg
        call    pairs
        mov     si, [cs:ebase]
        xor     bx, bx
.c:     cmp     byte [cs:nflg + bx], 1
        je      .k
        mov     ax, [si]
        cmp     ax, [es:si + shadow]
        jne     .s
        cmp     byte [cs:oflg + bx], 0
        jne     .s
        inc     bx
        add     si, 2
.t:     cmp     bx, 80
        jb      .c
        ret
.s:     mov     dx, bx
.s1:    inc     bx
        add     si, 2
        cmp     bx, 80
        jae     .s2
        cmp     byte [cs:nflg + bx], 0
        jne     .s2
        mov     ax, [si]
        cmp     ax, [es:si + shadow]
        jne     .s1
        cmp     byte [cs:oflg + bx], 0
        jne     .s1
.s2:    push    bx
        push    si
        mov     cx, bx
        sub     cx, dx
        mov     bp, [cs:ebase]
        shr     bp, 1
        add     bp, dx
        call    emit
        pop     si
        pop     bx
        jnc     .t
        ret
.k:     mov     ax, [si]
        cmp     ax, [es:si + shadow]
        jne     .kd
        mov     ax, [si + 2]
        cmp     ax, [es:si + shadow + 2]
        jne     .kd
        cmp     byte [cs:oflg + bx], 1
        je      .k2
.kd:    call    ekanji
        jc      .r
.k2:    add     bx, 2
        add     si, 4
        jmp     .t
.r:     ret

; DS:SI = a row of 80 cells -> ES:DI = 80 bytes: 0 single, 1 lead, 2 trail
pairs:  mov     cx, 80
.l:     lodsw
        cmp     al, 81h
        jb      .s
        cmp     cx, 1
        je      .s
        xor     al, 20h
        sub     al, 0A1h
        cmp     al, 3Ch
        jae     .s
        mov     al, [si]
        cmp     al, 40h
        jb      .s
        cmp     al, 7Fh
        je      .s
        cmp     al, 0FDh
        jae     .s
        mov     ax, 0201h
        stosw
        inc     si
        inc     si
        dec     cx
        loop    .l
        ret
.s:     xor     al, al
        stosb
        loop    .l
        ret

; BX = the column of a lead cell, SI = the cell: op 05 col row p p a (the kanji ROM pattern) into the block; CF = no answer
ekanji: mov     di, [cs:eptr]
        cmp     di, LIM - 6
        jbe     .h
        call    eflush
        jc      .r
        mov     di, bdat
.h:     mov     ax, [si]
        mov     dx, [si + 2]
        mov     [es:si + shadow], ax
        mov     [es:si + shadow + 2], dx
        mov     ch, ah
        mov     ah, al
        mov     al, dl
        call    kjidx
        mov     dx, ax
        mov     al, 5
        mov     ah, bl
        stosw
        mov     al, [cs:erow]
        mov     ah, dh
        stosw
        mov     al, dl
        mov     ah, ch
        and     ah, 7Fh
        stosw
        mov     [cs:eptr], di
        mov     ax, [cs:curd]
        mov     dx, [cs:ebase]
        shr     dx, 1
        add     dx, bx
        sub     ax, dx
        cmp     ax, 2
        jae     .ok
        mov     word [cs:curd], NOCUR
.ok:    clc
.r:     ret

; the operations so far to the sub CPU (CX, SI kept): CF = no answer
eflush: mov     di, [cs:eptr]
        cmp     di, bdat
        je      .z
        xor     al, al
        stosb
        mov     word [cs:eptr], bdat
        push    cx
        push    si
        call    sendblk
        pop     si
        pop     cx
.z:     ret

; the screen moved up by k rows (k = 1..24: the text VRAM rows 0..24-k are the shadow rows k..24): op 02 k, the shadow likewise
scroll: mov     dl, 1
.k:     mov     al, 160
        mul     dl
        mov     di, ax
        add     di, shadow
        xor     si, si
        mov     al, 24
        sub     al, dl
        mov     cl, 80
        mul     cl
        mov     cx, ax
        repe cmpsw
        je      .hit
        inc     dl
        cmp     dl, 23
        jbe     .k
        clc
        ret
.hit:   mov     di, bdat
        mov     al, 2
        stosb
        mov     al, dl
        stosb
        xor     al, al
        stosb
        push    dx
        call    sendblk
        pop     dx
        jc      .r
        push    ds
        push    cs
        pop     ds
        mov     ax, 160
        mul     dl
        mov     si, ax
        add     si, shadow
        mov     di, shadow
        mov     cx, 2000
        shr     ax, 1
        sub     cx, ax
        rep movsw
        mov     cx, ax
        mov     ax, 0720h
        rep stosw
        pop     ds
        mov     ax, 80
        mul     dl
        mov     bx, [cs:curd]
        sub     bx, ax
        jae     .c
        mov     bx, NOCUR
.c:     mov     [cs:curd], bx
        clc
.r:     ret

; the cursor: BDA 40:50h column, row; 40:60h the shape (bit 5 of the start: none); blinks every 8 ticks
cursor: push    ds
        mov     ax, 40h
        mov     ds, ax
        mov     al, [51h]
        mov     dl, 80
        mul     dl
        mov     dl, [50h]
        xor     dh, dh
        add     ax, dx
        mov     dx, [60h]
        pop     ds
        mov     bx, ax
        mov     al, dh
        and     al, 1Fh
        mov     ah, dl
        and     ah, 1Fh
        cmp     ah, 8
        jae     .s
        shl     al, 1
        shl     ah, 1
        inc     ah
.s:     cmp     al, 15
        jbe     .a
        mov     al, 15
.a:     cmp     ah, 15
        jbe     .b
        mov     ah, 15
.b:     cmp     al, ah
        jbe     .o
        xchg    al, ah
.o:     test    dh, 20h
        jnz     .no
        cmp     bx, 2000
        jae     .no
        test    byte [cs:blink], 8
        jz      .v
.no:    mov     bx, NOCUR
.v:     mov     di, bdat
        mov     cl, 0
        cmp     ax, [cs:cshape]
        je      .sh
        mov     [cs:cshape], ax
        mov     byte [es:di], 3
        inc     di
        stosw
        mov     cl, 1
.sh:    cmp     bx, [cs:curd]
        jne     .chg
        or      cl, cl
        jz      .x
.chg:   mov     bp, [cs:curd]
        mov     [cs:curd], bx
        cmp     bp, 2000
        jae     .new
        xor     dl, dl
        call    .cell
.new:   mov     bp, bx
        cmp     bp, 2000
        jae     .end
        mov     dl, 80h
        call    .cell
.end:   xor     al, al
        stosb
        jmp     sendblk
.x:     ret
.cell:  cmp     byte [cs:sj], 0
        jne     .ck
.one:   mov     al, 1
        stosb
        stosb
        mov     ax, bp
        mov     cl, 80
        div     cl
        xchg    al, ah
        stosw
        mov     si, bp
        shl     si, 1
        mov     ax, [si]
        mov     [es:si + shadow], ax
        and     ah, 7Fh
        or      ah, dl
        stosw
        ret
.ck:    push    bx
        mov     ax, bp
        mov     cl, 80
        div     cl
        mov     [cs:erow], al
        mov     bl, ah
        xor     bh, bh
        mov     al, 160
        mul     byte [cs:erow]
        mov     [cs:ebase], ax
        mov     si, ax
        push    di
        mov     di, nflg
        call    pairs
        pop     di
        mov     al, [cs:nflg + bx]
        or      al, al
        jnz     .kp
        pop     bx
        jmp     .one
.kp:    cmp     al, 2
        jne     .kl
        dec     bx
.kl:    mov     si, bx
        shl     si, 1
        add     si, [cs:ebase]
        mov     ax, [si]
        mov     cx, [si + 2]
        mov     [es:si + shadow], ax
        mov     [es:si + shadow + 2], cx
        mov     byte [es:di], 5
        mov     [es:di + 1], bl
        mov     bl, [cs:erow]
        mov     [es:di + 2], bl
        and     ah, 7Fh
        or      ah, dl
        mov     [es:di + 5], ah
        mov     ah, al
        mov     al, cl
        call    kjidx
        mov     [es:di + 3], ah
        mov     [es:di + 4], al
        add     di, 6
        pop     bx
        ret

; AH = lead byte, AL = trail byte (Shift-JIS) -> AX = the kanji ROM pattern number (as kj_idx of the shim)
kjidx:  push    bx
        push    si
        mov     bx, ax
        cmp     bh, 0A0h
        jb      .a
        sub     bh, 40h
.a:     sub     bh, 81h
        shl     bh, 1
        add     bh, 21h
        cmp     bl, 9Fh
        jb      .c
        inc     bh
        sub     bl, 7Eh
        jmp     short .d
.c:     cmp     bl, 80h
        jb      .e
        dec     bx
.e:     sub     bl, 1Fh
.d:     mov     al, bl
        and     al, 60h
        shr     al, 1
        shr     al, 1
        shr     al, 1
        mov     ah, bh
        and     ah, 70h
        or      al, ah
        shr     al, 1
        shr     al, 1
        xor     ah, ah
        mov     si, ax
        mov     al, bh
        and     al, 0Fh
        ror     al, 1
        ror     al, 1
        ror     al, 1
        mov     ah, al
        and     ax, 01E0h
        and     bl, 1Fh
        or      al, bl
        or      ah, [cs:si + kjtab]
        pop     si
        pop     bx
        ret
kjtab:  db      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 1, 0, 4, 6, 8, 0, 10, 12, 14, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0

; the block at blk (the TEST header, then bdat up to DI) to the sub CPU: CF = no answer
sendblk:
        push    ds
        push    cs
        pop     ds
        mov     cx, di
        mov     si, blk
        sub     cx, si
        call    subcmd
        pop     ds
        ret

; the command of CX bytes at DS:SI to the sub CPU (shared RAM +2); CF = no answer
subcmd: push    ax
        push    dx
        call    subhalt
        jc      .rel
        mov     dx, SHRAM
        xor     al, al
        out     dx, al
        inc     dx
        out     dx, al
        inc     dx
        shr     cx, 1
        jnc     .e
        lodsb
        out     dx, al
        inc     dx
.e:     jcxz    .d
.c:     lodsw
        out     dx, al
        inc     dx
        mov     al, ah
        out     dx, al
        inc     dx
        loop    .c
.d:     clc
.rel:   mov     dx, SUBCTL
        mov     al, 2
        out     dx, al
        pop     dx
        pop     ax
        ret

subhalt:
        xor     ah, ah
        call    subwait
        jc      .r
        mov     dx, SUBCTL
        mov     al, 82h
        out     dx, al
        mov     ah, 80h
        call    subwait
.r:     ret

subwait:
        push    bx
        push    cx
        mov     dx, SUBCTL
        mov     bx, 16
.o:     xor     cx, cx
.i:     in      al, dx
        and     al, 80h
        cmp     al, ah
        je      .ok
        loop    .i
        dec     bx
        jnz     .o
        stc
        jmp     short .r
.ok:    clc
.r:     pop     cx
        pop     bx
        ret

; the 6809 routine to $9800 (fmxt.s09 of the shim is not used while hooked): MOVE from the shared RAM +20h, 96 bytes at a time (DS = ES = CS)
ldeng:  mov     si, gx_eng
        mov     bp, 9800h
        mov     bx, gx_englen
.mv:    mov     dx, bx
        cmp     dx, 96
        jbe     .l
        mov     dx, 96
.l:     mov     di, mvb
        mov     al, 3Fh
        stosb
        mov     cx, 8
        mov     al, 'Y'
        rep stosb
        mov     al, 91h
        stosb
        mov     ax, 0A09Fh
        stosw
        mov     ax, bp
        xchg    al, ah
        stosw
        xor     al, al
        stosb
        mov     al, dl
        stosb
        mov     al, 90h
        stosb
        mov     cx, mvb + 1Eh
        sub     cx, di
        xor     al, al
        rep stosb
        mov     cx, dx
        rep movsb
        mov     cx, di
        push    si
        mov     si, mvb
        sub     cx, si
        call    subcmd
        pop     si
        jc      .r
        add     bp, dx
        sub     bx, dx
        jnz     .mv
.r:     ret

busy:   db      1
fmoff:  db      0
sj:     db      0
blink:  db      0
in10:   db      0
skip:   db      0
erow:   db      0
old10:  dd      0
blk:    db      3Fh, 'YYYYYYYY', 93h, 98h, 00h, 90h
bdat:   times   114 db 0
vseg:   dw      0B800h
sbofs:  dw      0
curd:   dw      NOCUR
cshape: dw      0FFFFh
eptr:   dw      bdat
ebase:  dw      0
twait:  db      1
tidle:  db      0
oflg:   times   80 db 0
nflg:   times   80 db 0
mvb:    times   128 db 0
%include "src/fmgxeng.inc"

; ---- the end of the install: the shadow (the cleared screen), resident up to its end
tsr:    push    cs
        pop     es
        mov     di, shadow
        mov     cx, 2000
        mov     ax, 0720h
        cld
        rep stosw
        mov     byte [busy], 0
        mov     dx, (shadow - $$ + 100h + 4000 + 15) >> 4
        mov     ax, 3100h
        int     21h

shadow:                                 ; 4000 bytes: the screen as drawn (over the install code)

install:
        mov     dx, banner
        mov     ah, 9
        int     21h
        mov     si, 81h
.sk:    lodsb
        cmp     al, ' '
        je      .sk
        cmp     al, '/'
        jne     .a
        lodsb
        or      al, 20h
        cmp     al, 'u'
        jne     usage
        mov     byte [uopt], 1
        jmp     .sk
.a:     cmp     al, 13
        jne     usage
        xor     bx, bx
        mov     ah, 0F7h
        int     10h
        or      bx, bx
        jnz     .h
        mov     dx, m_nohk
        jmp     fail
.h:     mov     [hkp], bx
        mov     [hkp + 2], es
        mov     [sbofs], dx
        cmp     word [es:bx + 2], 0
        je      .new
        cmp     byte [uopt], 0
        jne     uninst
        mov     dx, m_already
        jmp     fail
.new:   cmp     byte [uopt], 0
        je      .cfg
        mov     dx, m_notin
        jmp     fail
.cfg:   mov     ah, 0F5h
        int     10h
        or      al, al
        jnz     .c2
        mov     dx, m_wide
        jmp     fail
.c2:    mov     ah, 0F4h
        int     10h
        test    al, 8
        jz      .c3
        mov     dx, m_fm
        jmp     fail
.c3:    mov     [old10 + 2], cs
        mov     word [old10], i10dir
        call    setmode
        push    cs
        pop     es
        call    axfont
        cli
        les     bx, [hkp]
        mov     word [es:bx], gx_tick
        mov     [es:bx + 2], cs
        sti
        push    cs
        pop     es
        call    gaiji
        jc      .nosub
        call    reinit
        jc      .nosub
        mov     es, [2Ch]
        mov     ah, 49h
        int     21h
        mov     dx, m_ok
        mov     ah, 9
        int     21h
        mov     ax, 3510h
        int     21h
        mov     [old10], bx
        mov     [old10 + 2], es
        mov     dx, gx_i10
        mov     ax, 2510h
        int     21h
        jmp     tsr
.nosub: cli
        les     bx, [hkp]
        xor     ax, ax
        mov     [es:bx], ax
        mov     [es:bx + 2], ax
        sti
        mov     dx, m_nosub
        jmp     fail

; old10 before the vector is taken: INT 10h itself
i10dir: int     10h
        retf    2

uninst: mov     ax, [es:bx + 2]
        mov     [useg], ax
        push    es
        push    bx
        mov     ax, 3510h
        int     21h
        mov     ax, es
        cmp     ax, [useg]
        jne     .nr
        cmp     bx, gx_i10
        je      .ok
.nr:    mov     dx, m_chain
        jmp     fail
.ok:    pop     bx
        pop     es
        mov     si, [sbofs]
        inc     byte [es:si]
        cli
        xor     ax, ax
        mov     [es:bx], ax
        mov     [es:bx + 2], ax
        sti
        push    ds
        mov     ds, [useg]
        mov     al, [fmoff]
        lds     dx, [old10]
        push    ax
        mov     ax, 2510h
        int     21h
        pop     ax
        pop     ds
        push    cs
        pop     es
        or      al, al
        jnz     .fm
        mov     di, bdat
        mov     ax, 0004h
        stosw
        call    sendblk
        mov     dx, 0FDA0h
        mov     al, 0Fh
        out     dx, al
        mov     ah, 0F4h
        int     10h
        mov     ah, 0F3h
        int     10h
.fm:    les     bx, [hkp]
        mov     bx, [sbofs]
        dec     byte [es:bx]
        mov     es, [useg]
        mov     ah, 49h
        int     21h
        mov     dx, m_off
        mov     ah, 9
        int     21h
        mov     ax, 4C00h
        int     21h

usage:  mov     dx, m_use
fail:   mov     ah, 9
        int     21h
        mov     ax, 4C01h
        int     21h

; the font of the Shift-JIS modes in axbuf: CP437 with the JIS X 0201 glyphs of Shinonome (5Ch, 7Eh, A1h-DFh)
axfont: mov     si, vgafont16
        mov     di, axbuf
        mov     cx, 2048
        cld
        rep movsw
        mov     si, shnm16
        mov     dx, shnm16n
.c:     lodsb
        xor     ah, ah
        mov     cl, 4
        shl     ax, cl
        mov     di, ax
        add     di, axbuf
        mov     cx, 8
        rep movsw
        dec     dx
        jnz     .c
        ret

; 256 gaiji (sub ROM command 35h, JIS 7521h on): gaiji k = the characters 2k (left) and 2k+1 (right); 0-127 CP437, 128-255 the Shift-JIS modes
gaiji:  xor     bx, bx
.g:     mov     di, mvb
        mov     al, 35h
        stosb
        mov     ax, bx
        mov     dl, 94
        div     dl
        add     ax, 2175h
        stosw
        mov     si, bx
        mov     cl, 5
        shl     si, cl
        add     si, vgafont16
        cmp     bx, 128
        jb      .s
        add     si, axbuf - vgafont16 - 4096
.s:     mov     cx, 16
.r:     mov     al, [si]
        mov     ah, [si + 16]
        stosw
        inc     si
        loop    .r
        mov     cx, di
        mov     si, mvb
        sub     cx, si
        call    subcmd
        jc      .x
        inc     bx
        cmp     bx, 256
        jb      .g
        clc
.x:     ret

banner: db      'FMGX: XT text on the FM-11 graphic screen', 13, 10, '$'
m_use:  db      'usage: FMGX [/U]', 13, 10, '$'
m_nohk: db      'the BIOS shim has no hook (INT 10h AH=F7h)', 13, 10, '$'
m_already: db   'already resident', 13, 10, '$'
m_notin: db     'not resident', 13, 10, '$'
m_wide: db      'no text VRAM in this configuration', 13, 10, '$'
m_fm:   db      'the FM mode has no text VRAM', 13, 10, '$'
m_nosub: db     'the sub CPU does not answer', 13, 10, '$'
m_ok:   db      'resident', 13, 10, '$'
m_off:  db      'removed', 13, 10, '$'
m_chain: db     'INT 10h was hooked after FMGX: not removed', 13, 10, '$'
uopt:   db      0
hkp:    dd      0
useg:   dw      0

%include "thirdparty/vgafont16/vgafont16.inc"
%include "thirdparty/shinonome16/shnm16.inc"
axbuf:
