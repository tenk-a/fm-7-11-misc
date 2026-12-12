; kkfep.asm: KKFEP.SYS / KKFEP.COM (-DCOM) - kana-kanji FEP (MS-KANJI API, INT 16h) for FM-11 DOS
; -DPC98: KKFEP98.SYS / KKFEP98.COM for PC-98 (INT 18h, text VRAM A000h)
        bits    16
        cpu     8086
%ifdef COM
        org     100h
        jmp     com_start
%ifndef PC98
%define HI
%endif
%else
        org     0
%endif

dev_hdr:
        dd      -1
        dw      0C000h
        dw      strategy
        dw      interrupt
        db      'MS$KANJI'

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
        or      al, al
        jnz     .c
        jmp     cmd_init
.c:     cmp     al, 3
        je      .ioctl
        cmp     al, 4
        je      .z
        cmp     al, 5
        jne     ok
        mov     ax, 0300h
        jmp     short done
.ioctl: cmp     word [es:bx + 12h], 4
        jb      .z
        mov     word [es:bx + 12h], 4
        les     di, [es:bx + 0Eh]
        mov     ax, kk_entry
        stosw
        mov     ax, cs
        stosw
        jmp     short ok
.z:     mov     word [es:bx + 12h], 0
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

kk_entry:
        push    bp
        mov     bp, sp
        push    bx
        push    cx
        push    dx
        push    si
        push    di
        push    ds
        push    es
        cld
        push    cs
        pop     ds
        les     bx, [bp + 6]
        mov     ax, [es:bx]
        cmp     ax, 1
        je      .ask
        cmp     ax, 2
        je      .ok
        cmp     ax, 3
        je      .ok
        cmp     ax, 5
        je      .mode
        mov     ax, -1
        jmp     short .x
.ask:   les     di, [es:bx + 4]
        mov     si, kkname
        mov     cx, 32
        rep     movsb
        jmp     short .ok
.mode:  mov     ax, [es:bx + 2]
        test    ax, 8000h
        jnz     .set
        mov     al, 1
        add     al, [fep_on]
        mov     [es:bx + 2], ax
        jmp     short .ok
.set:   test    al, 1
        jz      .s1
        mov     bx, fep_off
        call    priv_call
        jmp     short .ok
.s1:    test    al, 2
        jz      .ok
        mov     byte [fep_on], 1
.ok:    xor     ax, ax
.x:     pop     es
        pop     ds
        pop     di
        pop     si
        pop     dx
        pop     cx
        pop     bx
        pop     bp
        retf    4

%ifdef PC98
con_hdr:
        dd      -1
        dw      8003h
        dw      con_strat
        dw      con_intr
        db      'CON     '

crh:    dw      0, 0
o_strat: dd     0
o_intr: dd      0
ocon:   dd      0
myrh:   db      22, 0, 4
        dw      0
        times 8 db 0
        db      0
        dw      mybyte, 0
        dw      1, 0
mybyte: db      0
via_con: db     0
mkf:    db      0
rdf:    db      0
eat1:   db      0
my_cs:  dw      0
cv_ss:  dw      0
cv_sp:  dw      0

con_strat:
        mov     [cs:crh], bx
        mov     [cs:crh + 2], es
        retf

con_intr:
        mov     [cs:cv_ss], ss
        mov     [cs:cv_sp], sp
        cli
        mov     ss, [cs:my_cs]
        mov     sp, cstk_top
        sti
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
        les     bx, [crh]
        mov     al, [es:bx + 2]
        cmp     al, 4
        je      .rd
        cmp     al, 5
        je      .nd
        cmp     al, 6
        je      .st
        cmp     al, 7
        je      .fl
.fw:    call    o_call
        jmp     short .x
.fl:    xor     ax, ax
        mov     [outp], ax
        mov     [outn], ax
        mov     [pbk_v], al
        call    o_call
        mov     byte [mkf], 0
        jmp     short .x
.st:    call    q_has
        jnc     .ok
        call    o_call
        call    q_has
        jnc     .ok
        jmp     short .x
.nd:    call    q_has
        jnc     .nd1
        call    o_call
        call    q_has
        jc      .x
.nd1:   mov     [es:bx + 0Dh], al
        jmp     short .ok
.rd:    mov     cx, [es:bx + 12h]
        les     di, [es:bx + 0Eh]
.l:     jcxz    .d
        call    con_getc
        stosb
        dec     cx
        jmp     short .l
.d:     les     bx, [crh]
.ok:    mov     word [es:bx + 3], 0100h
.x:     pop     es
        pop     ds
        pop     bp
        pop     di
        pop     si
        pop     dx
        pop     cx
        pop     bx
        pop     ax
        cli
        mov     ss, [cs:cv_ss]
        mov     sp, [cs:cv_sp]
        sti
        retf

o_call:
        mov     byte [via_con], 1
        push    ds
        push    es
        push    bx
        call    far [o_strat]
        pop     bx
        pop     es
        pop     ds
        push    ds
        push    es
        push    bx
        call    far [o_intr]
        pop     bx
        pop     es
        pop     ds
        mov     byte [via_con], 0
        ret

o_read1:
        push    es
        push    bx
        mov     word [myrh + 3], 0
        mov     word [myrh + 12h], 1
        mov     [myrh + 10h], cs
        push    cs
        pop     es
        mov     bx, myrh
        mov     byte [rdf], 1
        call    o_call
        mov     byte [rdf], 0
        pop     bx
        pop     es
        ret

q_has:
        push    bx
        call    q_peek
        pop     bx
        ret

con_getc:
        push    bx
        push    cx
        push    di
        push    es
.a:     call    q_get
        jnc     .r
        call    o_read1
        cmp     byte [mkf], 0
        je      .c
        mov     byte [mkf], 0
        jmp     short .a
.c:     mov     al, [mybyte]
.r:     pop     es
        pop     di
        pop     cx
        pop     bx
        ret

kbd_isr:
        cmp     ah, 13h
        jne     .k
        mov     [cs:cur_dx], dx
        jmp     i_chain
.k:     cmp     byte [cs:in_fep], 0
        jne     i_chain
        cmp     ah, 1
        jbe     i_fep
i_chain:
        jmp     far [cs:old_kbd]
%else
kbd_isr:
        cmp     ah, 13h
        je      i_ias13
        cmp     ah, 14h
        je      i_ias14
        cmp     byte [cs:in_fep], 0
        jne     i_chain
        test    ah, 0EEh
        jz      i_fep
i_chain:
        jmp     far [cs:old_kbd]

i_ias13:
        cmp     al, 1
        ja      i_chain
        push    ds
        push    cs
        pop     ds
        jb      .set
        mov     dx, [ias]
        and     dl, 7Fh
        cmp     byte [fep_on], 0
        je      .r
        or      dl, 80h
        jmp     short .r
.set:   mov     [ias], dx
        test    dl, 80h
        jz      .off
        mov     byte [fep_on], 1
        jmp     short .r
.off:   push    ax
        push    bx
        mov     bx, fep_off
        call    priv_call
        pop     bx
        pop     ax
.r:     pop     ds
        iret

i_ias14:
        cmp     al, 2
        ja      i_chain
        push    ds
        push    cs
        pop     ds
        jb      .set
        mov     al, [ias_sh]
        jmp     short .r
.set:   mov     [ias_sh], al
.r:     pop     ds
        iret
%endif

%ifdef PC98
i_fep:
        mov     [cs:sv_ss], ss
        mov     [cs:sv_sp], sp
        mov     ss, [cs:my_cs]
        mov     sp, stk_top
        sti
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
        cld
        mov     [fn], ah
        mov     byte [zf_out], 0
        mov     byte [in_fep], 1
        call    fep_main
        mov     byte [in_fep], 0
        pop     es
        pop     ds
        pop     bp
        pop     di
        pop     si
        pop     dx
        pop     cx
        pop     bx
        cmp     byte [cs:fn], 1
        jne     .r
        mov     bh, 1
        cmp     byte [cs:zf_out], 0
        je      .r
        mov     bh, 0
.r:     cli
        mov     ss, [cs:sv_ss]
        mov     sp, [cs:sv_sp]
        iret
%else
i_fep:
        push    bx
        push    ds
        push    cs
        pop     ds
        mov     [fn], ah
        mov     byte [zf_out], 0
        mov     bx, fep_main
        call    priv_call
        pop     ds
        pop     bx
        push    bp
        mov     bp, sp
        and     word [bp + 6], 0FFBFh
        cmp     byte [cs:zf_out], 0
        je      .n
        or      word [bp + 6], 40h
.n:     pop     bp
        iret
%endif

priv_call:
        push    cx
        push    dx
        push    si
        push    di
        push    bp
        push    es
        cmp     byte [cs:in_fep], 0
        jne     .d
        mov     byte [cs:in_fep], 1
        mov     [cs:sv_ss], ss
        mov     [cs:sv_sp], sp
        cli
        push    cs
        pop     ss
        mov     sp, stk_top
        sti
        cld
        call    bx
        cli
        mov     ss, [cs:sv_ss]
        mov     sp, [cs:sv_sp]
        sti
        mov     byte [cs:in_fep], 0
        jmp     short .x
.d:     cld
        call    bx
.x:     pop     es
        pop     bp
        pop     di
        pop     si
        pop     dx
        pop     cx
        ret

old_call:
        pushf
        call    far [old_kbd]
        ret

raw_read:
        mov     ah, [fn]
        and     ah, 10h
        jmp     short old_call

fep_main:
        test    byte [fn], 1
        jnz     fep_peek
fep_read:
%ifdef PC98
        mov     byte [eat1], 0
.t:     cmp     byte [via_con], 0
        je      .g
        mov     bx, [outp]
        cmp     byte [rdf], 0
        jne     .rp
        cmp     bx, [outn]
        jb      .n
        cmp     byte [eat1], 0
        je      .g
.n:     mov     ax, 0082h
        ret
.rp:    cmp     bx, [outn]
        jae     .g
        mov     byte [mkf], 1
        mov     ax, 3420h
        ret
.g:
%endif
        call    q_get
        jnc     .q
        call    pend_draw
        call    raw_read
        call    handle_key
%ifdef PC98
        mov     byte [eat1], 1
        jc      .t
%else
        jc      fep_read
%endif
.q:     ret

fep_peek:
        call    q_peek
        jnc     .q
        call    pend_draw
        mov     ah, [fn]
        call    old_call
%ifdef PC98
        or      bh, bh
%endif
        jz      .none
        call    wants
        jnc     .q
        call    raw_read
        call    handle_key
        jc      fep_peek
        mov     [pbk], ax
        mov     byte [pbk_v], 1
.q:     ret
.none:  mov     byte [zf_out], 1
        ret

fep_off:
        mov     byte [fep_on], 0
        call    kke_busy
        jz      .r
        call    commit
        call    disp_update
.r:     ret

q_get:
        cmp     byte [pbk_v], 0
        je      .o
        mov     byte [pbk_v], 0
        mov     ax, [pbk]
        clc
        ret
.o:     mov     bx, [outp]
        cmp     bx, [outn]
        jae     .e
        mov     al, [outq + bx]
        xor     ah, ah
        inc     bx
        mov     [outp], bx
        cmp     bx, [outn]
        jb      .k
        xor     bx, bx
        mov     [outp], bx
        mov     [outn], bx
.k:     clc
        ret
.e:     stc
        ret

q_peek:
        cmp     byte [pbk_v], 0
        je      .o
        mov     ax, [pbk]
        clc
        ret
.o:     mov     bx, [outp]
        cmp     bx, [outn]
        jae     .e
        mov     al, [outq + bx]
        xor     ah, ah
        clc
        ret
.e:     stc
        ret

handle_key:
        mov     [rawk], ax
        cmp     ax, [hotkey]
        jne     .nh
        call    kke_busy
        jnz     .nh
        xor     byte [fep_on], 1
        stc
        ret
.nh:    cmp     byte [fep_on], 0
        je      .pass
        mov     ax, [rawk]
        call    map_key
        mov     [ekey], ax
        call    kke_busy
        jnz     .go
        mov     ax, [ekey]
        call    is_start
        jnc     .pass
        call    disp_origin
.go:    mov     ax, [ekey]
        cmp     ax, 0FFFFh
        je      .eat
        call    kke_key
        call    disp_update
.eat:   stc
        ret
.pass:  mov     ax, [rawk]
        clc
        ret

wants:
        push    ax
        cmp     ax, [hotkey]
        jne     .nh
        call    kke_busy
        jz      .y
.nh:    cmp     byte [fep_on], 0
        je      .n
        call    kke_busy
        jnz     .y
        pop     ax
        push    ax
        call    map_key
        call    is_start
        jc      .y
.n:     pop     ax
        clc
        ret
.y:     pop     ax
        stc
        ret

map_key:
%ifdef PC98
        call    map98
        or      al, al
        jz      .ext
%else
        or      al, al
        jz      .ext
        cmp     al, 0E0h
        jne     .a
        or      ah, ah
        jnz     .ext
%endif
.a:     xor     ah, ah
        cmp     al, 0Dh
        je      .cr
        cmp     al, 08h
        je      .bs
        cmp     al, 1Bh
        je      .esc
        cmp     al, 09h
        je      .tab
        cmp     al, 20h
        jb      .no
        cmp     al, 7Eh
        jbe     .r
        cmp     al, 0A1h
        jb      .no
        cmp     al, 0DFh
        jbe     .r
.no:    mov     ax, 0FFFFh
.r:     ret
.cr:    mov     ax, KK_ENTER
        ret
.bs:    mov     ax, KK_BS
        ret
.esc:   mov     ax, KK_ESC
        ret
.tab:   mov     ax, KK_TAB
        ret
.ext:   mov     al, ah
        xor     ah, ah
        cmp     al, 4Bh
        je      .lf
        cmp     al, 4Dh
        je      .rt
        cmp     al, 48h
        je      .up
        cmp     al, 50h
        je      .dn
        cmp     al, 40h
        jb      .no
        cmp     al, 44h
        ja      .no
        add     ax, KK_F6 - 40h
        ret
.lf:    mov     ax, KK_LEFT
        ret
.rt:    mov     ax, KK_RIGHT
        ret
.up:    mov     ax, KK_UP
        ret
.dn:    mov     ax, KK_DOWN
        ret

%ifdef PC98
map98:
        cmp     ah, 3Ah
        jb      .f
        cmp     ah, 3Dh
        ja      .f
        push    bx
        mov     bl, ah
        xor     bh, bh
        mov     ah, [ar98 + bx - 3Ah]
        pop     bx
        xor     al, al
        ret
.f:     or      al, al
        jnz     .r
        cmp     ah, 67h
        jb      .z
        cmp     ah, 6Bh
        ja      .z
        sub     ah, 27h
        ret
.z:     mov     ah, 0FFh
.r:     ret

ar98:   db      48h, 4Bh, 4Dh, 50h
%endif

is_start:
        cmp     ax, 21h
        jb      .n
        cmp     ax, 7Eh
        jbe     .y
        cmp     ax, 0A1h
        jb      .n
        cmp     ax, 0DFh
        ja      .n
.y:     stc
        ret
.n:     clc
        ret

; ---- the preedit on the screen at the cursor: FM mode (the fmstr stream) or text VRAM

%ifdef PC98
disp_origin:
        mov     ax, [cur_dx]
        and     ax, 0FFEh
        mov     [voff], ax
        shr     ax, 1
        mov     bl, 80
        div     bl
        mov     [org_y], al
        mov     [org_x], ah
        mov     word [pw], 0
        mov     byte [drawn], 1
        mov     cx, 80
        mov     al, ah
        xor     ah, ah
        sub     cx, ax
        mov     [savn], cx
        push    ds
        push    es
        push    cs
        pop     es
        mov     si, [voff]
        mov     di, savebuf
        mov     ax, [vseg]
        mov     ds, ax
        push    cx
        push    si
        rep     movsw
        pop     si
        pop     cx
        add     si, 2000h
        mov     di, savatr
        rep     movsw
        pop     es
        pop     ds
        ret
%else
disp_origin:
        mov     byte [fmm], 0
        mov     byte [dosv], 2
        cmp     byte [fm11], 0
        je      .v
        mov     ax, 0F5FFh
        int     10h
        mov     byte [dosv], 0
        cmp     al, 0FFh
        je      .v
        push    ax
        mov     ah, 0F4h
        int     10h
        pop     bx
        mov     byte [dosv], 1
        or      bl, bl
        jz      .fm
        test    al, 8
        jz      .v
.fm:    mov     byte [fmm], 1
.v:     mov     ah, 3
        xor     bh, bh
        int     10h
        mov     [org_x], dl
        mov     [org_y], dh
        push    es
        mov     ax, 40h
        mov     es, ax
        mov     ax, [es:4Ah]
        mov     dx, [es:4Eh]
        pop     es
        or      ax, ax
        jz      .c80
        cmp     ax, 132
        jbe     .c
.c80:   mov     ax, 80
.c:     mov     [cols], ax
        mov     word [pw], 0
        mov     byte [drawn], 1
        cmp     byte [fmm], 0
        jne     .r
        push    es
        mov     ax, 0B800h
        mov     es, ax
        mov     di, dx
        cmp     byte [dosv], 0
        je      .b
        push    di
        mov     ah, 0FEh
        int     10h
        pop     ax
        cmp     byte [dosv], 2
        jne     .b
        mov     byte [dosv], 0
        cmp     di, ax
        jne     .dv
        mov     ax, es
        cmp     ax, 0B800h
        je      .b
.dv:    mov     byte [dosv], 1
.b:     mov     [vseg], es
        mov     al, [org_y]
        mul     byte [cols]
        add     al, [org_x]
        adc     ah, 0
        shl     ax, 1
        add     ax, di
        mov     [voff], ax
        mov     cx, [cols]
        mov     al, [org_x]
        xor     ah, ah
        sub     cx, ax
        mov     [savn], cx
        push    ds
        mov     si, [voff]
        mov     ds, [vseg]
        push    cs
        pop     es
        mov     di, savebuf
        rep     movsw
        pop     ds
        pop     es
.r:     ret
%endif

pend_draw:
        cmp     byte [drawn], 0
        jne     .r
        call    kke_busy
        jz      .r
        call    disp_origin
        jmp     draw
.r:     ret

disp_update:
        cmp     byte [drawn], 0
        je      .r
        call    kke_busy
        jz      erase
        mov     ax, [outp]
        cmp     ax, [outn]
        jb      erase
        jmp     draw
.r:     ret

clen:
        mov     al, [dtxt + si]
        cmp     al, 81h
        jb      .one
        cmp     al, 9Fh
        jbe     .two
        cmp     al, 0E0h
        jb      .one
        cmp     al, 0FCh
        ja      .one
.two:   mov     ax, 2
        ret
.one:   mov     ax, 1
        ret

draw:
        call    kke_disp
        mov     ax, [cols]
        mov     bl, [org_x]
        xor     bh, bh
        sub     ax, bx
        dec     ax
        jns     .a
        xor     ax, ax
.a:     mov     [avail], ax
        xor     bx, bx
        mov     cx, [dn]
        cmp     cx, ax
        jbe     .w0
        mov     bx, cx
        sub     bx, ax
        cmp     bx, [dcur]
        jbe     .w0
        mov     bx, [dcur]
.w0:    xor     si, si
.al:    cmp     si, bx
        jae     .ald
        call    clen
        add     si, ax
        jmp     short .al
.ald:   mov     [ws], si
        mov     di, si
.wl:    cmp     di, [dn]
        jae     .wd
        xchg    si, di
        call    clen
        xchg    si, di
        mov     dx, di
        add     dx, ax
        sub     dx, si
        cmp     dx, [avail]
        ja      .wd
        add     di, ax
        jmp     short .wl
.wd:    sub     di, si
        mov     [ww], di
        cmp     byte [fmm], 0
        je      .v
        push    cs
        pop     es
        mov     di, sbuf
        call    put_loc
        mov     si, [ws]
        mov     cx, [ww]
        mov     dl, 0FFh
.fl:    jcxz    .fe
        mov     bl, [dattr + si]
        cmp     bl, dl
        je      .fc
        mov     dl, bl
        mov     al, 11h
        stosb
        xor     bh, bh
        mov     al, [fmattr + bx]
        stosb
.fc:    mov     al, [dtxt + si]
        stosb
        inc     si
        dec     cx
        jmp     short .fl
.fe:    mov     ax, 0711h
        stosw
        mov     cx, [pw]
        sub     cx, [ww]
        jbe     .fs
        mov     al, ' '
        rep     stosb
.fs:    call    put_str
        jmp     short .cur
.v:     mov     es, [vseg]
        mov     di, [voff]
        mov     si, [ws]
        mov     cx, [ww]
%ifdef PC98
.vl:    jcxz    .ve
        mov     bl, [dattr + si]
        xor     bh, bh
        mov     bl, [vattr + bx]
        push    cx
        call    clen
        pop     cx
        cmp     al, 2
        je      .vk
        mov     al, [dtxt + si]
        xor     ah, ah
        call    .put
        inc     si
        dec     cx
        jmp     short .vl
.vk:    mov     ax, [dtxt + si]
        call    sjis2jis
        sub     al, 20h
        call    .put
        or      al, 80h
        call    .put
        add     si, 2
        sub     cx, 2
        jmp     short .vl
.put:   mov     [es:di], ax
        mov     [es:di + 2000h], bl
        add     di, 2
        ret
.ve:    mov     cx, [pw]
        sub     cx, [ww]
        jbe     .vs
        mov     si, [ww]
        shl     si, 1
        push    si
        push    di
        push    cx
        add     si, savebuf
        rep     movsw
        pop     cx
        pop     di
        pop     si
        add     si, savatr
        add     di, 2000h
        rep     movsw
.vs:
%else
.vl:    jcxz    .ve
        mov     bl, [dattr + si]
        xor     bh, bh
        mov     ah, [vattr + bx]
        mov     al, [dtxt + si]
        stosw
        inc     si
        dec     cx
        jmp     short .vl
.ve:    mov     cx, [pw]
        sub     cx, [ww]
        jbe     .vs
        mov     si, [ww]
        shl     si, 1
        add     si, savebuf
        rep     movsw
.vs:    call    v_report
%endif
.cur:   mov     ax, [ww]
        mov     [pw], ax
        mov     ax, [dcur]
        sub     ax, [ws]
        add     al, [org_x]
        mov     dl, al
        jmp     short set_cur

erase:
        cmp     byte [drawn], 0
        je      .r
        mov     byte [drawn], 0
        mov     cx, [pw]
        mov     word [pw], 0
        cmp     byte [fmm], 0
        je      .v
        push    cs
        pop     es
        mov     di, sbuf
        call    put_loc
        mov     ax, 0711h
        stosw
        mov     al, ' '
        rep     stosb
        call    put_str
        jmp     short .c
.v:     mov     es, [vseg]
        mov     di, [voff]
        mov     si, savebuf
%ifdef PC98
        push    di
        push    cx
        rep     movsw
        pop     cx
        pop     di
        add     di, 2000h
        mov     si, savatr
        rep     movsw
%else
        rep     movsw
        call    v_report
%endif
.c:     mov     dl, [org_x]
        jmp     short set_cur
.r:     ret

%ifdef PC98
set_cur:
        mov     al, 160
        mul     byte [org_y]
        xor     dh, dh
        add     dx, dx
        add     dx, ax
        mov     ah, 13h
        int     18h
        ret

sjis2jis:
        cmp     al, 0E0h
        jb      .a
        sub     al, 40h
.a:     sub     al, 81h
        shl     al, 1
        add     al, 21h
        cmp     ah, 9Fh
        jb      .b
        inc     al
        sub     ah, 7Eh
        ret
.b:     cmp     ah, 80h
        jb      .c
        dec     ah
.c:     sub     ah, 1Fh
        ret
%else
set_cur:
        mov     dh, [org_y]
        mov     ah, 2
        xor     bh, bh
        int     10h
        ret
%endif

put_loc:
        mov     al, 12h
        stosb
        mov     al, [org_x]
        stosb
        mov     al, [org_y]
        stosb
        ret

put_str:
        mov     cx, di
        mov     bx, sbuf
        sub     cx, bx
        mov     ah, 0F6h
        int     10h
        ret

v_report:
        cmp     byte [dosv], 0
        je      .r
        mov     es, [vseg]
        mov     di, [voff]
        mov     cx, [savn]
        mov     ah, 0FFh
        int     10h
.r:     ret

old_kbd: dd     0
%ifdef PC98
hotkey: dw      0B500h
cur_dx: dw      0
%else
hotkey: dw      4400h
%endif
ias:    dw      45h
pbk:    dw      0
outp:   dw      0
rawk:   dw      0
ekey:   dw      0
sv_ss:  dw      0
sv_sp:  dw      0
pw:     dw      0
cols:   dw      80
%ifdef PC98
vseg:   dw      0A000h
%else
vseg:   dw      0B800h
%endif
voff:   dw      0
in_fep: db      0
fep_on: db      0
fn:     db      0
zf_out: db      0
ias_sh: db      0
pbk_v:  db      0
drawn:  db      0
org_x:  db      0
org_y:  db      0
fmm:    db      0
dosv:   db      0
fm11:   db      0
fmattr: db      05h, 06h, 0Fh
%ifdef PC98
vattr:  db      0A1h, 0C1h, 0E5h
%else
vattr:  db      0Bh, 0Eh, 70h
%endif
kkname: dw      1
        db      'KKFEP   '
        db      '0.10'
        db      '0000'
        times 14 db 0

%include "kkeng.asm"
%include "kktab.inc"

; ---- the init (the dictionary is read just above the resident part)

%ifdef COM
com_start:
        mov     sp, stk_top
        call    init_start
        mov     dx, devname
        mov     ax, 3D00h
        int     21h
        jc      .new
        mov     bx, ax
        mov     ah, 3Eh
        int     21h
        mov     dx, msg_inst
        mov     ah, 9
        int     21h
        mov     ax, 4C01h
        int     21h
.new:   mov     byte [drvpath], 0
        mov     ax, [2Ch]
        or      ax, ax
        jz      .e3
        mov     es, ax
        xor     si, si
.e1:    cmp     word [es:si], 0
        je      .e2
        inc     si
        jmp     short .e1
.e2:    add     si, 4
        mov     di, drvpath
        call    copy_word
.e3:    push    cs
        pop     es
        mov     si, 81h
        call    parse_opts
        mov     di, [2]
        call    init_load
        jnc     .k
        mov     ax, res_end + 15
        mov     cl, 4
        shr     ax, cl
        mov     bx, cs
        add     ax, bx
.k:     mov     bx, cs
        sub     ax, bx
%ifdef HI
        call    hi_move
        jc      .k1
        mov     ax, 10h
.k1:
%endif
        mov     [brk_seg], ax
        call    put_res
        call    hook_kbd
        mov     ah, 52h
        int     21h
        mov     ax, [es:bx + 22h]
        mov     [dev_hdr], ax
        mov     ax, [es:bx + 24h]
        mov     [dev_hdr + 2], ax
        cli
        mov     word [es:bx + 22h], dev_hdr
        mov     [es:bx + 24h], cs
        sti
        mov     ax, [2Ch]
        or      ax, ax
        jz      .tsr
        mov     es, ax
        mov     ah, 49h
        int     21h
.tsr:   mov     dx, [brk_seg]
        mov     ax, 3100h
        int     21h
%endif

cmd_init:
        call    init_start
        les     bx, [rh]
        les     si, [es:bx + 12h]
        call    skip_sp
        mov     di, drvpath
        call    copy_word
        cmp     byte [es:si], 0
        jne     .po
        inc     si
.po:    call    parse_opts
%ifdef PC98
        push    es
        xor     ax, ax
        mov     es, ax
        mov     al, [es:501h]
        pop     es
        and     al, 7
        inc     ax
        cmp     al, 5
        jbe     .m5
        mov     al, 5
.m5:    mov     cl, 13
%else
        int     12h
        mov     cl, 6
%endif
        shl     ax, cl
        sub     ax, 1000h
        mov     di, ax
        call    init_load
        jc      .fail
        mov     [brk_seg], ax
        mov     word [brk_off], 0
        jmp     short .hook
.fail:  mov     [brk_seg], cs
        mov     word [brk_off], res_end
.hook:  mov     ax, [brk_off]
        add     ax, 15
        mov     cl, 4
        shr     ax, cl
        add     ax, [brk_seg]
        mov     bx, cs
        sub     ax, bx
        call    put_res
        call    hook_kbd
        les     bx, [rh]
        mov     ax, [brk_off]
        mov     [es:bx + 0Eh], ax
        mov     ax, [brk_seg]
        mov     [es:bx + 10h], ax
        jmp     ok

init_start:
        mov     dx, msg_hello
        mov     ah, 9
        int     21h
        call    kke_init
        mov     byte [dicname], 0
        mov     word [dic_nc], 8
        mov     word [hi_pg], 0
        mov     [hi_cs], cs
%ifndef PC98
        push    es
        xor     ax, ax
        mov     es, ax
        les     di, [es:11h * 4]
        mov     di, 2
        mov     si, shimname
        mov     cx, 8
        cld
        repe    cmpsb
        pop     es
        jne     .r
        mov     byte [fm11], 1
.r:
%endif
        mov     al, [fm11]
        mov     [ems_fix], al
        ret

%ifdef PC98
dk_open:
dk_read:
        stc
        ret
%endif

dl_choose:
%ifdef HI
        cmp     byte [opt_hi], 0
        je      .n
        cmp     byte [ems_fix], 0
        je      .n
        mov     ax, res_end + 15
        mov     cl, 4
        shr     ax, cl
        add     ax, [dl_dp]
        add     ax, 1023
        mov     cl, 10
        shr     ax, cl
        cmp     ax, 4
        ja      .n
        mov     [hi_pg], ax
.n:
%endif
        mov     ax, [dl_nb]
        add     ax, 15
        mov     cl, 4
        shr     ax, cl
        add     ax, [hi_pg]
        call    ems_take
        sub     ax, [hi_pg]
        jae     .g
        add     ax, [hi_pg]
        mov     word [hi_pg], 0
.g:     mov     cl, 4
        shl     ax, cl
        mov     dx, [dl_nb]
        cmp     ax, dx
        jae     .p1
        mov     dx, ax
.p1:    mov     [dic_eblk], dx
        mov     ax, [dl_nb]
        sub     ax, dx
        cmp     byte [opt_md], 'M'
        je      .mem
        cmp     byte [opt_md], 'D'
        je      .disk
        cmp     ax, 64
        jbe     .mem
.disk:  mov     al, 1
        ret
.mem:   xor     al, al
        ret

%ifdef HI
hi_move:
        mov     dx, [hi_pg]
        or      dx, dx
        jz      .no
        cmp     word [ems_n], 0
        je      .no
        mov     cl, 10
        shl     dx, cl
        cmp     ax, dx
        ja      .no
        push    ax
        add     ax, 63
        mov     cl, 6
        shr     ax, cl
        mov     dx, msg_hi
        call    put_kb
        pop     cx
        mov     bx, [ems_n]
        sub     bx, [hi_pg]
        mov     dx, cx
        mov     cl, 10
        shl     bx, cl
        mov     cx, dx
        add     bx, [dic_eseg]
        mov     dx, bx
        sub     dx, [hi_cs]
        add     [dic_seg], dx
        add     [dc_seg], dx
        add     [dic_cseg], dx
        add     [dk_cmseg], dx
        mov     dx, cx
        mov     cl, 3
        shl     dx, cl
        mov     cx, dx
        mov     es, bx
        xor     si, si
        xor     di, di
        cld
        rep     movsw
        pop     ax
        mov     ds, bx
        push    bx
        push    ax
        clc
        retf
.no:    stc
        ret
%endif

copy_word:
        mov     al, [es:si]
        cmp     al, ' '
        jbe     .e
        mov     [di], al
        inc     si
        inc     di
        jmp     short copy_word
.e:     mov     byte [di], 0
        ret

%ifdef PC98
KBD_VEC equ     18h * 4
%else
KBD_VEC equ     16h * 4
%endif

hook_kbd:
        xor     ax, ax
        mov     es, ax
        cli
        mov     ax, [es:KBD_VEC]
        mov     [old_kbd], ax
        mov     ax, [es:KBD_VEC + 2]
        mov     [old_kbd + 2], ax
        mov     word [es:KBD_VEC], kbd_isr
        mov     [es:KBD_VEC + 2], cs
        sti
%ifdef PC98
        mov     [my_cs], cs
        mov     ah, 52h
        int     21h
        les     di, [es:bx + 0Ch]
        mov     [ocon], di
        mov     [ocon + 2], es
        mov     ax, [es:di + 4]
        mov     [con_hdr + 4], ax
        mov     ax, [es:di + 6]
        mov     [o_strat], ax
        mov     [o_strat + 2], es
        mov     ax, [es:di + 8]
        mov     [o_intr], ax
        mov     [o_intr + 2], es
        mov     ah, 52h
        int     21h
        cli
        mov     ax, [es:bx + 22h]
        mov     [con_hdr], ax
        mov     ax, [es:bx + 24h]
        mov     [con_hdr + 2], ax
        mov     word [es:bx + 22h], con_hdr
        mov     [es:bx + 24h], cs
        mov     word [es:bx + 0Ch], con_hdr
        mov     [es:bx + 0Eh], cs
        sti
        les     di, [es:bx + 4]
.t:     cmp     di, 0FFFFh
        je      .d
        mov     cx, [es:di + 4]
        lea     si, [di + 6]
.e:     jcxz    .n
        test    byte [es:si + 5], 80h
        jz      .s
        mov     ax, [es:si + 7]
        cmp     ax, [ocon]
        jne     .s
        mov     ax, [es:si + 9]
        cmp     ax, [ocon + 2]
        jne     .s
        mov     word [es:si + 7], con_hdr
        mov     [es:si + 9], cs
.s:     add     si, 3Bh
        dec     cx
        jmp     short .e
.n:     les     di, [es:di]
        jmp     short .t
.d:
%endif
        ret

parse_opts:
.opt:   call    skip_sp
        cmp     al, ' '
        jb      .od
        cmp     al, '/'
        je      .sw
        mov     di, dicname
.dc:    mov     al, [es:si]
        cmp     al, ' '
        jbe     .dce
        mov     [di], al
        inc     si
        inc     di
        jmp     short .dc
.dce:   mov     byte [di], 0
        jmp     short .opt
.sw:    inc     si
        mov     al, [es:si]
        and     al, 0DFh
        cmp     al, 'K'
        je      .k
        cmp     al, 'E'
        je      .e
        cmp     al, 'C'
        je      .c
        cmp     al, 'M'
        je      .md
        cmp     al, 'D'
        je      .md
%ifdef HI
        cmp     al, 'H'
        jne     .o
        mov     byte [opt_hi], 1
.o:
%endif
        cmp     al, 'O'
        jne     .skip
        mov     byte [fep_on], 1
.skip:  mov     al, [es:si]
        cmp     al, ' '
        jbe     .opt
        inc     si
        jmp     short .skip
.k:     inc     si
        cmp     byte [es:si], ':'
        jne     .h0
        inc     si
.h0:    xor     dx, dx
.h1:    mov     al, [es:si]
        call    hexdig
        jc      .h2
        mov     cl, 4
        shl     dx, cl
        or      dl, al
        inc     si
        jmp     short .h1
.h2:    mov     [hotkey], dx
        jmp     short .skip
.e:     call    dec_arg
        mov     [ems_max], dx
        jmp     short .skip
.c:     call    dec_arg
        or      dx, dx
        jz      .skip
        cmp     dx, 16
        jbe     .c1
        mov     dx, 16
.c1:    mov     [dic_nc], dx
        jmp     short .skip
.md:    mov     [opt_md], al
        jmp     short .skip
.od:    ret

dec_arg:
        inc     si
        cmp     byte [es:si], ':'
        jne     .e0
        inc     si
.e0:    xor     dx, dx
.e1:    mov     al, [es:si]
        sub     al, '0'
        jb      .e2
        cmp     al, 9
        ja      .e2
        xor     ah, ah
        push    ax
        mov     ax, 10
        mul     dx
        pop     dx
        add     dx, ax
        inc     si
        jmp     short .e1
.e2:    ret

init_load:
        push    di
        cmp     byte [dicname], 0
        jne     .ld
        mov     si, drvpath
        mov     di, dicname
        mov     bx, di
.dp:    mov     al, [si]
        mov     [di], al
        inc     si
        inc     di
        cmp     al, '\'
        je      .dm
        cmp     al, ':'
        jne     .dz
.dm:    mov     bx, di
.dz:    or      al, al
        jnz     .dp
        mov     di, bx
        mov     si, defdic
.dd:    mov     al, [si]
        mov     [di], al
        inc     si
        inc     di
        or      al, al
        jnz     .dd
.ld:    mov     ax, res_end + 15
        mov     cl, 4
        shr     ax, cl
        mov     bx, cs
        add     ax, bx
        mov     [dic_seg], ax
        pop     di
        mov     dx, dicname
        call    dic_load
        pushf
        push    ax
        jc      .fail
        mov     dx, msg_dic
        jmp     short .fm
.fail:  mov     word [dic_nblk], 0
        mov     dx, msg_nofile
        cmp     byte [dl_err], 1
        je      .fm
        mov     dx, msg_bad
        cmp     byte [dl_err], 2
        je      .fm
        mov     dx, msg_mem
.fm:    mov     ah, 9
        int     21h
        mov     si, dicname
        call    put_asciiz
        mov     dx, msg_crlf
        mov     ah, 9
        int     21h
        cmp     word [dic_eblk], 0
        je      .ne
        mov     dx, msg_ems
        mov     ax, [dic_eblk]
        call    put_kb
.ne:    mov     dx, msg_dk
        cmp     byte [dic_disk], 0
        jne     .pk
        mov     dx, msg_cache
        cmp     byte [dic_ebank], 0
        je      .nc
.pk:    mov     ax, [dic_nc]
        call    put_kb
.nc:    pop     ax
        popf
        ret

put_res:
        add     ax, 63
        mov     cl, 6
        shr     ax, cl
        mov     dx, msg_res
put_kb:
        push    ax
        mov     ah, 9
        int     21h
        pop     ax
        call    put_dec
        mov     dx, msg_kb
        mov     ah, 9
        int     21h
        ret

put_dec:
        xor     cx, cx
        mov     bx, 10
.d:     xor     dx, dx
        div     bx
        push    dx
        inc     cx
        or      ax, ax
        jnz     .d
.p:     pop     dx
        add     dl, '0'
        mov     ah, 2
        int     21h
        loop    .p
        ret

skip_sp:
        mov     al, [es:si]
        cmp     al, ' '
        je      .s
        cmp     al, 9
        jne     .r
.s:     inc     si
        jmp     short skip_sp
.r:     ret

hexdig:
        sub     al, '0'
        jb      .n
        cmp     al, 9
        jbe     .y
        and     al, 0DFh
        sub     al, 'A' - '0'
        jb      .n
        cmp     al, 5
        ja      .n
        add     al, 10
.y:     clc
        ret
.n:     stc
        ret

put_asciiz:
        mov     dl, [si]
        or      dl, dl
        jz      .r
        mov     ah, 2
        int     21h
        inc     si
        jmp     short put_asciiz
.r:     ret

%include "kkload.asm"
%ifndef PC98
%include "kkdisk.asm"
%endif

defdic: db      'KKDIC.DIC', 0
opt_md: db      0
%ifdef HI
opt_hi: db      0
msg_hi: db      'KKFEP: program in EMS $'
%endif
msg_dk: db      'KKFEP: blocks read from the disk, cache $'
shimname: db    'FM11SHIM'
msg_ems: db     'KKFEP: EMS $'
msg_cache: db   'KKFEP: cache $'
msg_res: db     'KKFEP: memory $'
msg_kb: db      ' KB', 13, 10, '$'
%ifdef PC98
msg_hello: db   'KKFEP 0.10 PC-98: kana-kanji FEP (MS-KANJI API)', 13, 10, '$'
%else
msg_hello: db   'KKFEP 0.10: kana-kanji FEP (MS-KANJI API)', 13, 10, '$'
%endif
msg_dic: db     'KKFEP: dictionary $'
msg_nofile: db  'KKFEP: no dictionary (kana only): $'
msg_bad: db     'KKFEP: bad dictionary (kana only): $'
msg_mem: db     'KKFEP: no memory for the dictionary (kana only): $'
msg_crlf: db    13, 10, '$'
%ifdef COM
devname: db     'MS', 24h, 'KANJI', 0
msg_inst: db    'KKFEP: an MS-KANJI device is already there', 13, 10, '$'
%endif

        section .bss
stk             resb    1024
stk_top:
%ifdef PC98
cstk            resb    1024
cstk_top:
%endif
sbuf            resb    400
savebuf         resw    132
%ifdef PC98
savatr          resw    80
%endif
savn            resw    1
avail           resw    1
ws              resw    1
ww              resw    1
drvpath         resb    80
dicname         resb    80
brk_off         resw    1
brk_seg         resw    1
hi_pg           resw    1
hi_cs           resw    1
res_end:
