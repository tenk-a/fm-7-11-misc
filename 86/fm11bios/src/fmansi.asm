; FMANSI.SYS - DOS console (CON) driver for the FM-11 shim: the $FF commands of 9dOS and the PC-98 ESC sequences

        bits    16
        cpu     8086
        org     0

TA_REV   equ    01h
TA_BLINK equ    02h
TA_BOLD  equ    04h
TA_UNDER equ    08h
TA_HIDE  equ    10h
QSZ      equ    16
NPAR     equ    8

        dd      -1
        dw      8013h
        dw      strategy
        dw      interrupt
cname:  db      'CON     '

rqh:    dw      0, 0
ostr:   dw      0, 0
oint:   dw      0, 0

st:     db      0
slow:   db      0
dirty:  db      0
rgn:    db      0
top:    db      0
bot:    db      24
fcol:   db      7
bcol:   db      0
attr:   db      0
cattr:  db      7
eattr:  db      7
wrap:   db      1
cm0:    db      0
lastc:  db      0
rtw:    db      0
rth:    db      0
rtx:    db      0
rty:    db      0
rox:    db      0
roy:    db      0
svpos:  dw      0
svcol:  dw      0007h
svatr:  db      0
svok:   db      0
ft:     db      0
fa:     db      0
fh:     dw      0
fv:     db      0, 0
pfx:    db      0
np:     db      0
par:    times NPAR db 0
tn:     db      0
tx:     db      0
tc:     db      0
qh:     db      0
qn:     db      0
q:      times QSZ db 0

brg:    db      0, 1, 4, 5, 2, 3, 6, 7
ansi:   db      0, 2, 4, 6, 1, 3, 5, 7
c98:    db      2, 1, 3, 4, 6, 5, 7
sgrt:   db      1, TA_BOLD, 4, TA_UNDER, 5, TA_BLINK, 7, TA_REV, 8, TA_HIDE, 16, TA_HIDE, 2, 0
SGRN    equ     ($ - sgrt) / 2

T0      equ     0
S1      equ     1
S2      equ     2
U1      equ     81h
U2      equ     82h

%macro  FFC 2
        db      %1
        dw      %2
%endmacro

fft2:   FFC     S1, h_cursw
        FFC     S1, h_nop
        FFC     S1, h_nop
        FFC     S1, h_atcol
        FFC     S1, h_attr
        FFC     S1, h_fcol
        FFC     S1, h_bcol
        FFC     U2, h_goxy
        FFC     S2, h_movxy
        FFC     S1, h_movx
        FFC     S1, h_movy
        FFC     U2, h_rect
        FFC     T0, h_cls
        FFC     T0, h_arst
        FFC     S1, h_wrap
        FFC     U1, h_nop
        FFC     U1, h_nop
        FFC     U1, h_gox
        FFC     U1, h_goy
        FFC     U1, h_ctlm
        FFC     U1, putl
FFN2    equ     ($ - fft2) / 3
fft3:   FFC     S1, h_el
        FFC     S1, h_ed
        FFC     T0, h_csave
        FFC     T0, h_crest
        FFC     U1, h_il
        FFC     U1, h_dl
        FFC     U1, h_ich
        FFC     U1, h_dch
        FFC     U1, h_sup
        FFC     U1, h_sdn
        FFC     U2, h_rgn
        FFC     T0, h_rgnr
FFN3    equ     ($ - fft3) / 3

%macro  KEY 2
        db      %1
        dw      %2
%endmacro

esct:   KEY     '*', e_cls
        KEY     'D', e_ind
        KEY     'E', e_nel
        KEY     'M', e_ri
        KEY     '7', h_csave
        KEY     '8', h_crest
        KEY     'c', e_ris
        db      0
csit:   KEY     'A', e_cuu
        KEY     'B', e_cud
        KEY     'C', e_cuf
        KEY     'D', e_cub
        KEY     'H', e_cup
        KEY     'f', e_cup
        KEY     'J', e_ed
        KEY     'K', e_el
        KEY     'm', e_sgr
        KEY     's', e_scp
        KEY     'u', e_rcp
        KEY     'L', e_il
        KEY     'M', e_dl
        KEY     'n', e_dsr
        KEY     'G', e_cha
        KEY     '`', e_cha
        KEY     'd', e_vpa
        KEY     '@', e_ich
        KEY     'P', e_dch
        KEY     'S', e_su
        KEY     'T', e_sd
        KEY     'r', e_stbm
        db      0

sttab:  dw      s_esc, s_csi, s_eq1, s_eq2, s_drop, s_ffn, s_ffa

strategy:
        mov     [cs:rqh], bx
        mov     [cs:rqh + 2], es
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
        les     bx, [rqh]
        mov     al, [es:bx + 2]
        cmp     al, 8
        je      .wr
        cmp     al, 9
        je      .wr
        or      al, al
        jnz     .ni
        jmp     init
.ni:    cmp     byte [qn], 0
        je      .fw
        cmp     al, 4
        je      .rd
        cmp     al, 5
        je      .nd
        cmp     al, 6
        je      .ok
        cmp     al, 7
        jne     .fw
        mov     byte [qn], 0
        mov     byte [qh], 0
.fw:    pop     es
        pop     ds
        pop     bp
        pop     di
        pop     si
        pop     dx
        pop     cx
        pop     bx
        pop     ax
        push    es
        push    bx
        les     bx, [cs:rqh]
        call    far [cs:ostr]
        call    far [cs:oint]
        pop     bx
        pop     es
        retf
.wr:    mov     cx, [es:bx + 12h]
        lds     si, [es:bx + 0Eh]
        jcxz    .ok
.wl:    lodsb
        push    cx
        push    si
        push    ds
        push    cs
        pop     ds
        call    outch
        pop     ds
        pop     si
        pop     cx
        loop    .wl
        jmp     short .ok
.rd:    mov     cx, [es:bx + 12h]
        push    es
        push    bx
        les     di, [es:bx + 0Eh]
        xor     dx, dx
.rl:    jcxz    .re
        cmp     byte [qn], 0
        je      .re
        call    qget
        stosb
        inc     dx
        dec     cx
        jmp     .rl
.re:    pop     bx
        pop     es
        mov     [es:bx + 12h], dx
        jmp     short .ok
.nd:    mov     bl, [qh]
        xor     bh, bh
        mov     al, [q + bx]
        les     bx, [rqh]
        mov     [es:bx + 0Dh], al
.ok:    push    cs
        pop     ds
        les     bx, [rqh]
        mov     word [es:bx + 3], 0100h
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

i29:    push    ax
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
        call    outch
        pop     es
        pop     ds
        pop     bp
        pop     di
        pop     si
        pop     dx
        pop     cx
        pop     bx
        pop     ax
        iret

outch:  mov     bl, [st]
        or      bl, bl
        jnz     .sm
        cmp     al, 0FFh
        je      .ff
        cmp     byte [cm0], 0
        jne     putl
        cmp     al, 1Bh
        je      .esc
        jmp     putc
.ff:    mov     byte [st], 6
        ret
.esc:   mov     byte [st], 1
        ret
.sm:    xor     bh, bh
        shl     bx, 1
        jmp     [sttab + bx - 2]

s_ffn:  mov     byte [st], 0
        cmp     al, 0FFh
        jne     .n
        jmp     putc
.n:     mov     si, fft2
        sub     al, 20h
        cmp     al, FFN2
        jb      .f
        mov     si, fft3
        sub     al, 40h
        cmp     al, FFN3
        jae     s_drop.r
.f:     mov     ah, 3
        mul     ah
        add     si, ax
        lodsb
        mov     [ft], al
        mov     bx, [si]
        mov     [fh], bx
        mov     byte [fa], 0
        test    al, 3
        jnz     .a
        jmp     bx
.a:     mov     byte [st], 7
        ret

s_ffa:  mov     ah, [ft]
        sub     al, 32
        test    ah, 80h
        jnz     .u
        sub     al, 96
.u:     mov     bl, [fa]
        xor     bh, bh
        mov     [fv + bx], al
        inc     bx
        mov     [fa], bl
        and     ah, 3
        cmp     bl, ah
        jb      s_drop.r
        mov     byte [st], 0
        mov     ax, [fv]
        jmp     [fh]

s_drop: mov     byte [st], 0
.r:
h_nop:  ret

s_esc:  mov     byte [st], 0
        cmp     al, '['
        jne     .1
        mov     byte [st], 2
        push    ds
        pop     es
        mov     di, pfx
        mov     cx, NPAR + 2
        xor     al, al
        rep stosb
        ret
.1:     cmp     al, '='
        jne     .2
        mov     byte [st], 3
        ret
.2:     cmp     al, '('
        je      .d
        cmp     al, ')'
        je      .d
        cmp     al, '#'
        jne     .3
.d:     mov     byte [st], 5
        ret
.3:     mov     si, esct
disp:   cmp     byte [si], 0
        je      s_drop.r
        cmp     al, [si]
        je      .f
        add     si, 3
        jmp     disp
.f:     jmp     [si + 1]

s_eq1:  sub     al, 20h
        mov     [par], al
        mov     byte [st], 4
        ret
s_eq2:  sub     al, 20h
        mov     ah, [par]
        mov     byte [st], 0
        jmp     h_goxy

s_csi:  cmp     al, '0'
        jb      .n
        cmp     al, '9'
        ja      .n
        sub     al, '0'
        mov     cl, al
        mov     bl, [np]
        xor     bh, bh
        mov     al, 10
        mul     byte [par + bx]
        add     al, cl
        adc     ah, 0
        jz      .s
        mov     al, 255
.s:     mov     [par + bx], al
        ret
.n:     cmp     al, ';'
        jne     .f
        cmp     byte [np], NPAR - 1
        jae     .r
        inc     byte [np]
.r:     ret
.f:     cmp     al, '>'
        je      .p
        cmp     al, '?'
        je      .p
        cmp     al, '='
        jne     .g
.p:     mov     [pfx], al
        ret
.g:     mov     byte [st], 0
        cmp     al, 20h
        jae     .c
        jmp     outch
.c:     mov     si, csit
        cmp     byte [pfx], 0
        je      disp
        mov     ah, 1
        cmp     al, 'h'
        je      .m
        cmp     al, 'l'
        jne     .r
        dec     ah
.m:     mov     al, [par]
        cmp     byte [pfx], '?'
        jne     .gt
        cmp     al, 25
        jne     .r
.cs:    mov     al, ah
        jmp     h_cursw
.gt:    cmp     byte [pfx], '>'
        jne     .r
        xor     ah, 1
        cmp     al, 5
        je      .cs
        ret

p1:     mov     al, [par]
        or      al, al
        jnz     .r
        inc     ax
.r:     ret
p1m:    call    p1
        cmp     al, 127
        jbe     .r
        mov     al, 127
.r:     ret
dec1:   or      al, al
        jz      .r
        dec     ax
.r:     ret

e_cuu:  call    p1m
        neg     al
        jmp     h_movy
e_cud:  call    p1m
        jmp     h_movy
e_cuf:  call    p1m
        jmp     h_movx
e_cub:  call    p1m
        neg     al
        jmp     h_movx
e_cup:  mov     al, [par]
        call    dec1
        mov     ah, al
        mov     al, [par + 1]
        call    dec1
        jmp     h_goxy
e_cha:  call    p1
        dec     ax
        jmp     h_gox
e_vpa:  call    p1
        dec     ax
        jmp     h_goy
e_cls:  mov     byte [par], 2
e_ed:   mov     al, [par]
        push    ax
        call    h_ed
        pop     ax
        cmp     al, 2
        jne     p1.r
home:   xor     ax, ax
        jmp     h_goxy
e_el:   mov     al, [par]
        jmp     h_el
e_il:   call    p1
        jmp     h_il
e_dl:   call    p1
        jmp     h_dl
e_ich:  call    p1
        jmp     h_ich
e_dch:  call    p1
        jmp     h_dch
e_su:   call    p1
        jmp     h_sup
e_sd:   call    p1
        jmp     h_sdn
e_scp:  call    h_csave
        mov     ax, [fcol]
        mov     [svcol], ax
        mov     al, [attr]
        mov     [svatr], al
        mov     byte [svok], 1
        ret
e_rcp:  cmp     byte [svok], 0
        jne     .1
        call    h_arst
        jmp     home
.1:     call    h_crest
        mov     al, [svatr]
        call    h_attr
        mov     al, [svcol + 1]
        call    h_bcol
        mov     al, [svcol]
        jmp     h_fcol
e_dsr:  cmp     byte [par], 6
        jne     p1.r
        call    getpos
        mov     al, 1Bh
        call    qput
        mov     al, '['
        call    qput
        mov     al, dh
        inc     ax
        call    qdec
        mov     al, ';'
        call    qput
        mov     al, dl
        inc     ax
        call    qdec
        mov     al, 'R'
        jmp     qput
e_stbm: mov     ax, [par]
        or      al, ah
        jnz     .1
        call    h_rgnr
        jmp     home
.1:     mov     al, [par]
        call    dec1
        mov     ah, [par + 1]
        or      ah, ah
        jnz     .2
        mov     ah, 25
.2:     dec     ah
        call    h_rgn
        jmp     home
e_ind:  call    isv
        jz      .v
        mov     al, 0Ah
        jmp     tty
.v:     call    getpos
        mov     al, 1
        cmp     dh, [bot]
        jne     .d
        jmp     h_sup
.d:     jmp     h_movy
e_nel:  xor     al, al
        call    h_gox
        jmp     e_ind
e_ri:   call    getpos
        cmp     dh, [top]
        jne     .u
        mov     al, 1
        jmp     h_sdn
.u:     mov     al, -1
        jmp     h_movy
e_ris:  call    h_arst
        call    h_rgnr
        call    h_cls
        mov     al, 1
        jmp     h_cursw

e_sgr:  xor     bx, bx
.l:     push    bx
        mov     al, [par + bx]
        call    .one
        pop     bx
        inc     bx
        cmp     bl, [np]
        jbe     .l
        ret
.one:   or      al, al
        jnz     .n0
        jmp     h_arst
.n0:    mov     si, sgrt
        mov     cx, SGRN
.s:     cmp     al, [si]
        je      .bit
        inc     si
        inc     si
        loop    .s
        mov     bx, c98
        sub     al, 17
        cmp     al, 7
        jb      .col
        mov     bx, ansi
        sub     al, 13
        cmp     al, 8
        jb      .col
        sub     al, 10
        cmp     al, 8
        jae     .r
        push    ax
        push    bx
        mov     al, TA_REV
        call    .or
        pop     bx
        pop     ax
.col:   xlat
        jmp     h_fcol
.bit:   mov     al, [si + 1]
.or:    or      al, [attr]
        jmp     h_attr
.r:     ret

qput:   mov     bl, [qh]
        add     bl, [qn]
        cmp     bl, QSZ
        jae     .r
        xor     bh, bh
        mov     [q + bx], al
        inc     byte [qn]
.r:     ret
qdec:   xor     ah, ah
        mov     cl, 10
        div     cl
        or      al, al
        jz      .1
        push    ax
        call    qdec
        pop     ax
.1:     mov     al, ah
        add     al, '0'
        jmp     qput
qget:   mov     bl, [qh]
        xor     bh, bh
        mov     al, [q + bx]
        inc     byte [qh]
        dec     byte [qn]
        jnz     .r
        mov     byte [qh], 0
.r:     ret

getpos: mov     ah, 3
        xor     bh, bh
        int     10h
        ret
setpos: mov     ah, 2
        xor     bh, bh
        int     10h
        ret
cols:   push    ds
        mov     ax, 40h
        mov     ds, ax
        mov     al, [4Ah]
        pop     ds
        ret
isv:    push    ax
        mov     ah, 0F4h
        int     10h
        test    al, 8
        pop     ax
        ret

putc:   cmp     byte [slow], 0
        je      tty
        call    isv
        jnz     tty
        push    ax
        call    getpos
        pop     ax
        cmp     byte [rtw], 0
        je      .nr
        jmp     rput
.nr:    cmp     al, 0Dh
        jne     .n1
        mov     dl, 0
        jmp     setpos
.n1:    cmp     al, 0Ah
        je      .lf
        cmp     al, 8
        jne     .n2
        or      dl, dl
        jz      .r
        dec     dx
        jmp     setpos
.n2:    cmp     al, 7
        je      tty
.w:     call    wch
        inc     dx
        call    cols
        cmp     dl, al
        jb      setpos
        mov     dl, 0
.lf:    cmp     dh, [bot]
        jne     .d
        mov     ax, 0601h
        mov     ch, [top]
        call    scrw
        jmp     setpos
.d:     cmp     dh, 24
        jae     .s
        inc     dh
.s:     jmp     setpos
.r:     ret
putl:   cmp     al, 20h
        jb      .l
        cmp     al, 7Fh
        jne     putc
.l:     call    isv
        jz      .v
        push    ax
        mov     al, 10h
        call    tty
        pop     ax
        jmp     short tty
.v:     push    ax
        call    getpos
        pop     ax
        cmp     byte [rtw], 0
        je      putc.w
        call    rput.w
        mov     byte [lastc], 0
        ret
tty:    mov     ah, 0Eh
        mov     bx, 7
        int     10h
        ret
wch:    mov     ah, 9
        mov     bl, [cattr]
        xor     bh, bh
        mov     cx, 1
        int     10h
        ret

rput:   mov     bl, [lastc]
        mov     [lastc], al
        cmp     al, 0Dh
        je      .nl
        cmp     al, 0Ah
        jne     .1
        cmp     bl, 0Dh
        jne     .nl
        ret
.1:     cmp     al, 8
        je      .bs
        cmp     al, 7
        je      tty
        cmp     al, 20h
        jb      .r
.w:     mov     bx, [rtx]
        cmp     bh, [rth]
        jae     .r
        cmp     bl, [rtw]
        jb      .2
        cmp     byte [wrap], 0
        je      .r
        push    ax
        call    .nl
        pop     ax
        mov     [lastc], al
        mov     bh, [rty]
        cmp     bh, [rth]
        jae     .r
.2:     push    ax
        call    .cur
        pop     ax
        call    wch
        inc     byte [rtx]
        jmp     short .cur
.nl:    mov     byte [rtx], 0
        inc     byte [rty]
        mov     al, [rty]
        cmp     al, [rth]
        jae     .r
.cur:   mov     dx, [rtx]
        add     dl, [rox]
        add     dh, [roy]
        jmp     setpos
.bs:    cmp     byte [rtx], 0
        je      .r
        dec     byte [rtx]
        jmp     .cur
.r:     ret

setcol: mov     bx, brg
        mov     al, [bcol]
        call    cvc
        and     al, 7
        mov     ch, al
        mov     al, [fcol]
        call    cvc
        mov     ah, al
        mov     al, ch
        mov     cl, 4
        shl     ch, cl
        or      ch, ah
        mov     [eattr], ch
        mov     dl, [attr]
        test    dl, TA_REV
        jz      .1
        xchg    al, ah
        and     al, 7
.1:     test    dl, TA_BOLD
        jz      .2
        or      ah, 8
.2:     test    dl, TA_HIDE
        jz      .3
        mov     ah, al
.3:     shl     al, cl
        or      al, ah
        test    dl, TA_BLINK
        jz      .4
        or      al, 80h
.4:     mov     [cattr], al
        call    tint
        or      [dirty], al
setslow:
        mov     al, [dirty]
        or      al, [rgn]
        or      al, [rtw]
        mov     [slow], al
        ret
cvc:    mov     ah, al
        and     ax, 0807h
        xlat
        or      al, ah
        ret
tint:   mov     al, [cattr]
        xor     al, 7
        mov     ah, [eattr]
        xor     ah, 7
        or      al, ah
        ret

h_cursw:
        push    ax
        call    getpos
        pop     ax
        and     ch, 1Fh
        or      al, al
        jnz     .s
        or      ch, 20h
.s:     mov     ah, 1
        int     10h
        ret
h_atcol:
        mov     ah, al
        and     al, 0Fh
        mov     [fcol], al
        mov     cl, 4
        shr     ah, cl
        and     ah, 7
        mov     al, [attr]
        and     al, 0F8h
        or      al, ah
h_attr: and     al, 7Fh
        mov     [attr], al
        jmp     setcol
h_fcol: and     al, 0Fh
        mov     [fcol], al
        jmp     setcol
h_bcol: and     al, 0Fh
        mov     [bcol], al
        jmp     setcol
h_arst: mov     word [fcol], 0007h
        mov     byte [attr], 0
        jmp     setcol
h_wrap: mov     [wrap], al
        ret
h_ctlm: or      al, al
        mov     al, 0
        jnz     .s
        inc     ax
.s:     mov     [cm0], al
        ret

curp:   mov     ax, [rtx]
        cmp     byte [rtw], 0
        jne     .r
        call    getpos
        mov     ax, dx
.r:     ret
lim:    mov     bx, [rtw]
        or      bl, bl
        jnz     .r
        push    ax
        call    cols
        mov     bl, al
        pop     ax
        mov     bh, 25
.r:     ret
h_gox:  push    ax
        call    curp
        pop     bx
        mov     al, bl
        jmp     short h_goxy
h_goy:  push    ax
        call    curp
        pop     bx
        mov     ah, bl
h_goxy: call    lim
        cmp     al, bl
        jb      .1
        mov     al, bl
        dec     ax
.1:     cmp     ah, bh
        jb      go
        mov     ah, bh
        dec     ah
go:     mov     byte [lastc], 0
        cmp     byte [rtw], 0
        je      .a
        mov     [rtx], ax
        add     al, [rox]
        add     ah, [roy]
.a:     mov     dx, ax
        jmp     setpos
h_movx: xor     ah, ah
        jmp     short h_movxy
h_movy: mov     ah, al
        xor     al, al
h_movxy:
        push    ax
        call    curp
        mov     dx, ax
        call    lim
        pop     ax
        push    ax
        mov     cl, dl
        mov     ch, bl
        call    mvc
        mov     dl, cl
        pop     ax
        mov     al, ah
        mov     cl, dh
        mov     ch, bh
        call    mvc
        mov     dh, cl
        mov     ax, dx
        jmp     go
mvc:    cbw
        push    bx
        mov     bl, cl
        xor     bh, bh
        add     ax, bx
        jns     .p
        xor     ax, ax
.p:     mov     bl, ch
        cmp     ax, bx
        jb      .k
        mov     ax, bx
        dec     ax
.k:     mov     cl, al
        pop     bx
        ret

h_rect: or      al, al
        jz      .off
        or      ah, ah
        jz      .off
        push    ax
        call    getpos
        mov     [rox], dx
        call    cols
        sub     al, dl
        mov     ah, 25
        sub     ah, dh
        pop     bx
        cmp     al, bl
        jbe     .1
        mov     al, bl
.1:     cmp     ah, bh
        jbe     .2
        mov     ah, bh
.2:     mov     [rtw], ax
        mov     word [rtx], 0
        jmp     setslow
.off:   mov     word [rtw], 0
        jmp     setslow

h_cls:  call    clrall
        xor     ax, ax
        jmp     go
clrall: xor     ch, ch
        mov     dh, 24
        call    clr
        call    tint
        mov     [dirty], al
        jmp     setslow
clr:    call    cols
        dec     ax
        mov     dl, al
        xor     cl, cl
        mov     ax, 0600h
        mov     bh, [eattr]
        int     10h
        ret

h_el:   call    isv
        jnz     elx.r
        mov     bl, al
        call    getpos
elx:    push    dx
        call    cols
        mov     cl, al
        xor     ch, ch
        cmp     bl, 1
        jb      .e0
        je      .e1
        mov     dl, 0
        jmp     short .w
.e1:    mov     cl, dl
        inc     cx
        mov     dl, 0
        jmp     short .w
.e0:    sub     cl, dl
.w:     call    fill
        pop     dx
        jmp     setpos
.r:     ret
fill:   call    setpos
        mov     ax, 0920h
        mov     bl, [eattr]
        xor     bh, bh
        int     10h
        ret

h_ed:   cmp     al, 2
        jne     .p
        call    getpos
        push    dx
        call    clrall
        pop     dx
        jmp     setpos
.p:     call    isv
        jnz     .r
        mov     bl, al
        call    getpos
        push    bx
        call    elx
        pop     bx
        push    dx
        or      bl, bl
        jnz     .up
        cmp     dh, 24
        jae     .e
        mov     ch, dh
        inc     ch
        mov     dh, 24
        jmp     short .c
.up:    or      dh, dh
        jz      .e
        dec     dh
        xor     ch, ch
.c:     call    clr
.e:     pop     dx
.r:     ret

h_csave:
        call    getpos
        mov     [svpos], dx
        ret
h_crest:
        mov     dx, [svpos]
        jmp     setpos

h_il:   mov     ah, 7
        jmp     short ild
h_dl:   mov     ah, 6
ild:    call    isv
        jnz     scrw.r
        push    ax
        call    getpos
        pop     ax
        cmp     dh, [top]
        jb      scrw.r
        cmp     dh, [bot]
        ja      scrw.r
        mov     ch, dh
        call    scrw
        mov     dl, 0
        jmp     setpos
h_sdn:  mov     ah, 7
        jmp     short sud
h_sup:  mov     ah, 6
sud:    call    isv
        jnz     scrw.r
        mov     ch, [top]
scrw:   or      al, al
        jz      .r
        push    dx
        mov     dh, [bot]
        mov     bl, dh
        sub     bl, ch
        inc     bx
        cmp     al, bl
        jb      .k
        xor     al, al
.k:     push    ax
        call    cols
        dec     ax
        mov     dl, al
        pop     ax
        xor     cl, cl
        mov     bh, [eattr]
        int     10h
        pop     dx
.r:     ret

h_ich:  mov     ah, 1
        jmp     short idc
h_dch:  xor     ah, ah
idc:    call    isv
        jnz     scrw.r
        or      al, al
        jz      scrw.r
        mov     [tn], al
        push    ax
        call    cols
        mov     [tc], al
        call    getpos
        pop     ax
        push    dx
        mov     [tx], dl
        or      ah, ah
        jnz     .ins
        mov     cl, dl
.dl:    mov     al, cl
        add     al, [tn]
        jc      .df
        cmp     al, [tc]
        jae     .df
        mov     dl, al
        call    rdc
        mov     dl, cl
        call    wrc
        inc     cx
        jmp     .dl
.df:    mov     dl, cl
        mov     cl, [tc]
        sub     cl, dl
        jmp     short .fl
.ins:   mov     cl, [tc]
        dec     cx
.il:    mov     al, cl
        sub     al, [tn]
        jb      .if
        cmp     al, [tx]
        jb      .if
        mov     dl, al
        call    rdc
        mov     dl, cl
        call    wrc
        dec     cx
        jmp     .il
.if:    mov     dl, [tx]
        mov     cl, [tc]
        sub     cl, dl
        cmp     cl, [tn]
        jbe     .fl
        mov     cl, [tn]
.fl:    xor     ch, ch
        call    fill
        pop     dx
        jmp     setpos
rdc:    call    setpos
        mov     ah, 8
        xor     bh, bh
        int     10h
        ret
wrc:    push    ax
        call    setpos
        pop     ax
        mov     bl, ah
        mov     ah, 9
        xor     bh, bh
        push    cx
        mov     cx, 1
        int     10h
        pop     cx
        ret

h_rgn:  cmp     ah, al
        jbe     .r
        cmp     ah, 25
        jae     .r
        mov     [top], ax
        mov     byte [rgn], 1
        jmp     setslow
.r:     ret
h_rgnr: mov     word [top], 1800h
        mov     byte [rgn], 0
        jmp     setslow

init:   mov     ah, 52h
        int     21h
        add     bx, 22h
.f:     les     bx, [es:bx]
        cmp     bx, -1
        je      .nf
        test    byte [es:bx + 5], 80h
        jz      .f
        lea     di, [bx + 0Ah]
        mov     si, cname
        mov     cx, 8
        repe cmpsb
        jne     .f
        mov     ax, [es:bx + 6]
        mov     [ostr], ax
        mov     [ostr + 2], es
        mov     ax, [es:bx + 8]
        mov     [oint], ax
        mov     [oint + 2], es
        xor     ax, ax
        mov     es, ax
        cli
        mov     word [es:29h * 4], i29
        mov     [es:29h * 4 + 2], cs
        sti
        mov     ax, init
        jmp     short .e
.nf:    xor     ax, ax
.e:     les     bx, [rqh]
        mov     [es:bx + 0Eh], ax
        mov     [es:bx + 10h], cs
        jmp     interrupt.ok
