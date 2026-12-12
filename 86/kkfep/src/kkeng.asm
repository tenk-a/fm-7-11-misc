; kkeng.asm: kkfep conversion engine for the 8088 (the steps of tools/kkdic/src/kkeng.c)

K_U             equ     06h
K_XTU           equ     23h
K_N             equ     53h
K_CHO           equ     54h
K_VU            equ     55h
K_LAST          equ     55h
KT_KATA         equ     7Fh
KT_RAW          equ     7Eh
KS_VERB         equ     01h
KS_NOUN         equ     02h
KS_ONBIN        equ     04h
KS_VERBAL       equ     08h
WC_N            equ     0
WC_SX           equ     14
MAXY            equ     64
MAXSEG          equ     16
MAXC            equ     48
TXT             equ     64
OUTSZ           equ     512
LRNSZ           equ     1024
DISP            equ     256
SGSZ            equ     68
SG_ST           equ     0
SG_LEN          equ     1
SG_SEL          equ     2
SG_NT           equ     3
SG_T            equ     4
C_SEG           equ     16
C_FUZ           equ     12
C_ONE           equ     8
C_CONJ          equ     1
C_HIRA          equ     1
C_BUILTIN       equ     2
C_FUZONLY       equ     24
C_UNK           equ     48
C_INF           equ     0FFFFh
RM_NOUN         equ     0
RM_CONJ         equ     1
RM_ONBIN        equ     2
KK_ENTER        equ     100h
KK_BS           equ     101h
KK_ESC          equ     102h
KK_LEFT         equ     103h
KK_RIGHT        equ     104h
KK_UP           equ     105h
KK_DOWN         equ     106h
KK_TAB          equ     107h
KK_F6           equ     108h
KK_F7           equ     109h
KK_F8           equ     10Ah
KK_F9           equ     10Bh
KK_F10          equ     10Ch

; ---- dictionary

kcmp:
        push    si
        push    di
        push    cx
        mov     es, [dic_seg]
        mov     di, bx
        shl     di, 1
        shl     di, 1
        add     di, 256
        mov     si, [df_r]
        xor     cx, cx
.l:     xor     al, al
        cmp     cx, [df_n]
        jae     .z
        mov     al, [si]
.z:     inc     si
        cmp     [es:di], al
        jne     .x
        inc     di
        inc     cx
        cmp     cx, 4
        jb      .l
.x:     pop     cx
        pop     di
        pop     si
        ret

dic_find:
        mov     [df_r], si
        mov     [df_n], cx
        xor     dx, dx
        mov     bp, [dic_nblk]
.a:     cmp     dx, bp
        jae     .ad
        mov     bx, dx
        add     bx, bp
        shr     bx, 1
        call    kcmp
        jae     .a1
        inc     bx
        mov     dx, bx
        jmp     short .a
.a1:    mov     bp, bx
        jmp     short .a
.ad:    mov     [df_a], dx
        mov     bp, [dic_nblk]
.b:     cmp     dx, bp
        jae     .bd
        mov     bx, dx
        add     bx, bp
        shr     bx, 1
        call    kcmp
        ja      .b1
        inc     bx
        mov     dx, bx
        jmp     short .b
.b1:    mov     bp, bx
        jmp     short .b
.bd:    mov     [df_b], dx
        mov     ax, [df_a]
        or      ax, ax
        jz      .k0
        dec     ax
.k0:    mov     [df_k], ax
.kl:    mov     ax, [df_k]
        cmp     ax, [df_b]
        jb      .blk
        stc
        ret
.blk:   call    dic_blk
        jnc     .bok
        ret
.bok:   xor     di, di
.rec:   cmp     di, 1024
        jae     .nb
        mov     al, [es:di]
        or      al, al
        jz      .nb
        inc     di
        mov     ah, al
        and     ah, 0Fh
        mov     cl, 4
        shr     al, cl
        mov     bl, al
        xor     bh, bh
        mov     cl, ah
        xor     ch, ch
        add     al, ah
        mov     [df_cl], al
        lea     si, [df_cur + bx]
.cp:    jcxz    .cpd
        mov     al, [es:di]
        mov     [si], al
        inc     si
        inc     di
        dec     cx
        jmp     short .cp
.cpd:   mov     si, df_cur
        mov     bx, [df_r]
        mov     cl, [df_cl]
        xor     ch, ch
        mov     dx, [df_n]
.cmp:   jcxz    .ce
        or      dx, dx
        jz      .gt
        mov     al, [si]
        cmp     al, [bx]
        jb      .lt
        ja      .gt
        inc     si
        inc     bx
        dec     cx
        dec     dx
        jmp     short .cmp
.ce:    or      dx, dx
        jnz     .lt
        mov     cl, [es:di]
        xor     ch, ch
        lea     bx, [di + 1]
        clc
        ret
.gt:    stc
        ret
.lt:    mov     cl, [es:di]
        xor     ch, ch
        inc     di
.sk:    jcxz    .rec
        mov     al, [es:di]
        inc     di
        mov     ah, al
        and     al, 0Fh
        jnz     .sk1
        mov     al, [es:di]
        inc     di
.sk1:   test    ah, 80h
        jz      .sk2
        inc     di
.sk2:   xor     ah, ah
        add     di, ax
        dec     cx
        jmp     short .sk
.nb:    inc     word [df_k]
        jmp     .kl

; ---- small helpers

is_kana:
        cmp     al, 1
        jb      .n
        cmp     al, K_LAST
        ja      .n
        clc
        ret
.n:     stc
        ret

y_put:
        push    es
        mov     al, [ny]
        xor     ah, ah
        mov     di, ax
        add     ax, cx
        cmp     ax, MAXY
        ja      .x
        mov     [ny], al
        add     di, ybuf
        push    ds
        pop     es
        rep     movsb
.x:     pop     es
        ret

y_putk:
        mov     [tmpb], al
        mov     si, tmpb
        mov     cx, 1
        jmp     short y_put

y_putfw:
        sub     al, 20h
        xor     ah, ah
        shl     ax, 1
        add     ax, KT_fw
        mov     si, ax
        mov     cx, 2
        jmp     short y_put

roma_shift:
        dec     byte [nroma]
        mov     si, roma + 1
        mov     di, roma
        push    es
        push    ds
        pop     es
        mov     cx, 5
        rep     movsb
        pop     es
        ret

roma_look:
        xor     bp, bp
        xor     dl, dl
        mov     si, KT_roma
.e:     cmp     byte [si], 0
        je      .d
        mov     cl, [nroma]
        xor     ch, ch
        xor     bx, bx
.c:     mov     al, [si + bx]
        cmp     al, [roma + bx]
        jne     .nx
        inc     bx
        loop    .c
        cmp     bx, 5
        jae     .ex
        cmp     byte [si + bx], 0
        jne     .pf
.ex:    mov     bp, si
        jmp     short .nx
.pf:    mov     dl, 1
.nx:    add     si, 12
        jmp     short .e
.d:     ret

roma_feed:
        cmp     byte [nroma], 5
        jb      .a
        push    ax
        mov     al, [roma]
        call    y_putfw
        call    roma_shift
        pop     ax
.a:     mov     bl, [nroma]
        xor     bh, bh
        mov     [roma + bx], al
        inc     byte [nroma]
.lp:    cmp     byte [nroma], 0
        je      .r
        call    roma_look
        or      bp, bp
        jz      .nex
        mov     cl, [bp + 5]
        xor     ch, ch
        lea     si, [bp + 6]
        call    y_put
        mov     byte [nroma], 0
.r:     ret
.nex:   or      dl, dl
        jnz     .r
        mov     al, [roma]
        cmp     byte [nroma], 2
        jb      .fw
        cmp     al, [roma + 1]
        jne     .nn
        cmp     al, 'b'
        jb      .nn
        cmp     al, 'z'
        ja      .nn
        cmp     al, 'e'
        je      .nn
        cmp     al, 'i'
        je      .nn
        cmp     al, 'o'
        je      .nn
        cmp     al, 'u'
        je      .nn
        cmp     al, 'n'
        je      .nn
        mov     al, K_XTU
        call    y_putk
        jmp     short .sh
.nn:    cmp     al, 'n'
        jne     .fw
        mov     al, K_N
        call    y_putk
        jmp     short .sh
.fw:    call    y_putfw
.sh:    call    roma_shift
        jmp     short .lp

roma_flush:
        cmp     byte [nroma], 0
        je      .r
        mov     al, [roma]
        cmp     al, 'n'
        jne     .f
        mov     al, K_N
        call    y_putk
        jmp     short .s
.f:     call    y_putfw
.s:     call    roma_shift
        jmp     short roma_flush
.r:     ret

ch_feed:
        cmp     byte [alpha], 0
        jne     .fw
        cmp     al, 'A'
        jb      .rf
        cmp     al, 'Z'
        ja      .rf
        push    ax
        call    roma_flush
        pop     ax
        mov     byte [alpha], 1
.fw:    jmp     y_putfw
.rf:    jmp     roma_feed

kk_voice:
        cmp     ah, 1
        jne     .h
        cmp     al, K_U
        jne     .k
        mov     al, K_VU
        ret
.k:     cmp     al, 0Bh
        jb      .h
        cmp     al, 1Dh
        ja      .t
        test    al, 1
        jz      .h
        inc     al
        ret
.t:     cmp     al, 1Fh
        je      .i
        cmp     al, 21h
        je      .i
        cmp     al, 24h
        je      .i
        cmp     al, 26h
        je      .i
        cmp     al, 28h
        jne     .h
.i:     inc     al
        ret
.h:     cmp     al, 2Fh
        je      .p
        cmp     al, 32h
        je      .p
        cmp     al, 35h
        je      .p
        cmp     al, 38h
        je      .p
        cmp     al, 3Bh
        je      .p
        xor     al, al
        ret
.p:     add     al, ah
        ret

hk_feed:
        cmp     al, 0DEh
        jb      .n
        mov     ah, 1
        je      .v
        mov     ah, 2
.v:     mov     bl, [ny]
        or      bl, bl
        jz      .sym
        xor     bh, bh
        mov     al, [ybuf + bx - 1]
        call    is_kana
        jc      .sym
        push    bx
        call    kk_voice
        pop     bx
        or      al, al
        jz      .sym
        mov     [ybuf + bx - 1], al
        ret
.sym:   mov     byte [tmpw], 81h
        mov     al, 4Ah
        cmp     ah, 1
        je      .s1
        inc     al
.s1:    mov     [tmpw + 1], al
        mov     si, tmpw
        mov     cx, 2
        jmp     y_put
.n:     sub     al, 0A1h
        mov     bl, al
        xor     bh, bh
        mov     ax, bx
        shl     bx, 1
        add     bx, ax
        lea     si, [KT_hk + bx + 1]
        mov     cl, [KT_hk + bx]
        xor     ch, ch
        jmp     y_put

kana_lim:
        mov     al, [ybuf + bx]
        cmp     bl, [ny]
        jae     .x
        call    is_kana
        jc      .x
        inc     bx
        jmp     short kana_lim
.x:     ret

; ---- particles that can follow (rc_from, rc_lim, rc_mode) -> [rc_r]

reach:
        mov     [rc_r], di
        push    ds
        pop     es
        mov     cx, MAXY + 1
        xor     al, al
        rep     stosb
        mov     di, rvbuf
        mov     cx, MAXY + 1
        rep     stosb
        mov     bx, [rc_from]
        mov     si, [rc_r]
        mov     byte [si + bx], 1
        cmp     byte [rc_mode], RM_NOUN
        je      .z
        mov     byte [rvbuf + bx], 1
.z:     mov     [rc_pos], bx
.pl:    mov     bx, [rc_pos]
        cmp     bx, [rc_lim]
        jae     .d
        mov     si, [rc_r]
        cmp     byte [si + bx], 0
        je      .pn
        mov     si, KT_fuz
        mov     cl, [si]
        xor     ch, ch
        inc     si
        mov     [rc_cnt], cx
.fl:    mov     al, [si]
        mov     ah, [si + 1]
        mov     bx, [rc_pos]
        test    al, KS_VERB
        jz      .f1
        cmp     byte [rvbuf + bx], 0
        je      .fn
.f1:    cmp     bx, [rc_from]
        jne     .f2
        cmp     byte [rc_mode], RM_NOUN
        je      .f2
        test    al, KS_NOUN
        jnz     .fn
        cmp     byte [rc_mode], RM_ONBIN
        jne     .f2
        mov     dl, [si + 2]
        cmp     dl, 1Fh
        je      .f2
        cmp     dl, 20h
        je      .f2
        cmp     dl, 26h
        je      .f2
        cmp     dl, 27h
        jne     .fn
.f2:    mov     dl, ah
        xor     dh, dh
        add     dx, bx
        cmp     dx, [rc_lim]
        ja      .fn
        push    si
        lea     di, [ybuf + bx]
        add     si, 2
        mov     cl, ah
        xor     ch, ch
        repe    cmpsb
        pop     si
        jne     .fn
        mov     di, [rc_r]
        mov     cl, [di + bx]
        inc     cl
        add     di, dx
        mov     ch, [di]
        or      ch, ch
        jz      .st
        cmp     ch, cl
        jbe     .ns
.st:    mov     [di], cl
.ns:    test    al, KS_VERB | KS_VERBAL
        jz      .fn
        mov     bx, dx
        mov     byte [rvbuf + bx], 1
.fn:    mov     cl, ah
        xor     ch, ch
        add     si, cx
        add     si, 2
        dec     word [rc_cnt]
        jnz     .fl
.pn:    inc     word [rc_pos]
        jmp     .pl
.d:     ret

; ---- candidates

cand_add:
        mov     ax, [ca_tl]
        add     ax, [ca_nl]
        cmp     ax, TXT
        ja      .r
        cmp     byte [ncand], MAXC
        jae     .r
        mov     [ca_n], ax
        push    ds
        pop     es
        mov     di, cbuf
        mov     cx, [ca_tl]
        push    ds
        mov     si, [ca_txo]
        mov     ds, [ca_txs]
        rep     movsb
        pop     ds
        mov     si, [ca_tail]
        mov     cx, [ca_nl]
        rep     movsb
        xor     bx, bx
.dl:    cmp     bl, [ncand]
        jae     .add
        mov     al, [cn + bx]
        xor     ah, ah
        cmp     ax, [ca_n]
        jne     .dn
        mov     di, bx
        mov     cl, 6
        shl     di, cl
        add     di, ct
        mov     si, cbuf
        mov     cx, [ca_n]
        repe    cmpsb
        je      .r
.dn:    inc     bx
        jmp     short .dl
.add:   mov     di, bx
        mov     cl, 6
        shl     di, cl
        add     di, ct
        mov     si, cbuf
        mov     cx, [ca_n]
        mov     al, cl
        mov     [cn + bx], al
        rep     movsb
        shl     bx, 1
        mov     ax, [ca_cost]
        mov     [ccost + bx], ax
        inc     byte [ncand]
.r:     ret

seg_cost:
        mov     al, 7
        sub     al, [sc_fq]
        xor     ah, ah
        add     ax, C_SEG
        cmp     cl, 1
        jbe     .f
        dec     cl
.fl:    add     ax, C_FUZ
        dec     cl
        jnz     .fl
.f:     cmp     word [sc_p], 1
        jne     .o
        cmp     byte [sc_wc], WC_N
        jne     .o
        add     ax, C_ONE
.o:     cmp     byte [sc_wc], WC_N
        je      .c
        add     ax, C_CONJ
.c:     cmp     word [sc_p], 0
        jne     .b
        add     ax, C_BUILTIN
.b:     add     ax, [sc_hira]
        ret

scan_ent:
        mov     al, [sc_cb]
        mov     ah, al
        and     al, 1Fh
        mov     [sc_wc], al
        mov     cl, 5
        shr     ah, cl
        mov     [sc_fq], ah
        mov     word [sc_hira], C_HIRA
        mov     cx, [sc_tl]
        jcxz    .h
        push    ds
        mov     si, [sc_txo]
        mov     ds, [sc_txs]
.hl:    lodsb
        call    is_kana
        jnc     .hn
        pop     ds
        mov     word [sc_hira], 0
        jmp     short .h
.hn:    loop    .hl
        pop     ds
.h:     mov     word [se_list], 0
        mov     byte [se_cnt], 1
        cmp     byte [sc_wc], WC_N
        je      .je
        mov     bl, [sc_wc]
        xor     bh, bh
        shl     bx, 1
        mov     si, [KT_endp + bx]
        mov     al, [si]
        mov     [se_cnt], al
        inc     si
        mov     [se_list], si
.je:    cmp     byte [se_cnt], 0
        jne     .j
        ret
.j:     mov     ax, [sc_st]
        add     ax, [sc_p]
        mov     [se_ie], ax
        mov     byte [rc_mode], RM_NOUN
        mov     si, [se_list]
        or      si, si
        jz      .noe
        mov     cl, [si + 1]
        xor     ch, ch
        mov     dx, ax
        add     dx, cx
        cmp     dx, [sc_lim]
        ja      .next
        lea     di, [ybuf]
        add     di, ax
        push    si
        add     si, 2
        push    ds
        pop     es
        cmp     cx, cx
        repe    cmpsb
        pop     si
        jne     .next
        mov     [se_ie], dx
        mov     byte [rc_mode], RM_CONJ
        test    byte [si], KS_ONBIN
        jz      .noe
        mov     byte [rc_mode], RM_ONBIN
.noe:   mov     ax, [se_ie]
        cmp     ax, [sc_st]
        je      .next
        mov     [rc_from], ax
        mov     ax, [sc_lim]
        mov     [rc_lim], ax
        mov     di, rbuf
        call    reach
        cmp     byte [rc_mode], RM_ONBIN
        jne     .nob
        mov     bx, [se_ie]
        mov     byte [rbuf + bx], 0
.nob:   cmp     word [sc_L], 0
        jne     .lst
        mov     bx, [se_ie]
.el:    cmp     bx, [sc_lim]
        ja      .next
        mov     cl, [rbuf + bx]
        or      cl, cl
        jz      .en
        dec     cl
        push    bx
        call    seg_cost
        pop     bx
        mov     di, bx
        shl     di, 1
        add     di, [sc_ec]
        cmp     ax, [di]
        jae     .en
        mov     [di], ax
.en:    inc     bx
        jmp     short .el
.lst:   mov     bx, [sc_st]
        add     bx, [sc_L]
        cmp     bx, [sc_lim]
        ja      .next
        cmp     bx, [se_ie]
        jb      .next
        mov     cl, [rbuf + bx]
        or      cl, cl
        jz      .next
        dec     cl
        call    seg_cost
        mov     [ca_cost], ax
        mov     ax, [sc_txo]
        mov     [ca_txo], ax
        mov     ax, [sc_txs]
        mov     [ca_txs], ax
        mov     ax, [sc_tl]
        mov     [ca_tl], ax
        mov     ax, [sc_st]
        add     ax, [sc_p]
        mov     bx, ax
        add     ax, ybuf
        mov     [ca_tail], ax
        mov     ax, [sc_st]
        add     ax, [sc_L]
        sub     ax, bx
        mov     [ca_nl], ax
        call    cand_add
.next:  mov     si, [se_list]
        or      si, si
        jz      .x
        mov     cl, [si + 1]
        xor     ch, ch
        add     si, cx
        add     si, 2
        mov     [se_list], si
        dec     byte [se_cnt]
        jnz     .j
.x:     ret

scan:
        mov     word [sc_p], 0
        mov     byte [sc_cb], WC_SX | (3 << 5)
        mov     word [sc_tl], 0
        mov     [sc_txs], ds
        mov     word [sc_txo], ybuf
        call    scan_ent
        mov     word [sc_p], 1
.pl:    mov     ax, [sc_st]
        add     ax, [sc_p]
        cmp     ax, [sc_lim]
        ja      .x
        cmp     word [sc_p], 15
        ja      .x
        mov     si, [sc_st]
        add     si, ybuf
        mov     cx, [sc_p]
        call    dic_find
        jc      .pn
        mov     [sn_cnt], cx
        mov     [sn_seg], es
.cl:    cmp     word [sn_cnt], 0
        je      .pn
        mov     es, [sn_seg]
        mov     al, [es:bx]
        inc     bx
        mov     ah, al
        and     al, 0Fh
        mov     dl, WC_N
        jnz     .t1
        mov     al, [es:bx]
        inc     bx
.t1:    test    ah, 80h
        jz      .t2
        mov     dl, [es:bx]
        inc     bx
.t2:    xor     dh, dh
        mov     cl, 4
        shr     ah, cl
        and     ah, 7
        mov     cl, 5
        shl     ah, cl
        or      dl, ah
        mov     [sc_cb], dl
        xor     ah, ah
        or      al, al
        jnz     .t3
        mov     [sc_txs], ds
        mov     ax, [sc_st]
        add     ax, ybuf
        mov     [sc_txo], ax
        mov     ax, [sc_p]
        mov     [sc_tl], ax
        jmp     short .t4
.t3:    mov     [sc_tl], ax
        mov     [sc_txs], es
        mov     [sc_txo], bx
        add     bx, ax
.t4:    mov     [sn_bx], bx
        call    scan_ent
        mov     bx, [sn_bx]
        dec     word [sn_cnt]
        jmp     short .cl
.pn:    inc     word [sc_p]
        jmp     .pl
.x:     ret

dp_run:
        mov     bx, [dp_st]
.ci:    cmp     bx, [dp_lim]
        ja      .c0
        mov     di, bx
        shl     di, 1
        mov     word [dcost + di], C_INF
        inc     bx
        jmp     short .ci
.c0:    mov     bx, [dp_st]
        shl     bx, 1
        mov     word [dcost + bx], 0
        mov     ax, [dp_st]
        mov     [dp_i], ax
.il:    mov     bx, [dp_i]
        cmp     bx, [dp_lim]
        jae     .bt
        mov     di, bx
        shl     di, 1
        cmp     word [dcost + di], C_INF
        je      .in
.ec:    cmp     bx, [dp_lim]
        ja      .ec1
        mov     di, bx
        shl     di, 1
        mov     word [ecbuf + di], C_INF
        inc     bx
        jmp     short .ec
.ec1:   mov     ax, [dp_i]
        mov     [sc_st], ax
        mov     ax, [dp_lim]
        mov     [sc_lim], ax
        mov     word [sc_L], 0
        mov     word [sc_ec], ecbuf
        call    scan
        mov     ax, [dp_i]
        mov     [rc_from], ax
        mov     ax, [dp_lim]
        mov     [rc_lim], ax
        mov     byte [rc_mode], RM_NOUN
        mov     di, r2buf
        call    reach
        mov     bx, [dp_i]
        inc     bx
.kl:    cmp     bx, [dp_lim]
        ja      .in
        mov     di, bx
        shl     di, 1
        mov     ax, [ecbuf + di]
        mov     cl, [r2buf + bx]
        or      cl, cl
        jz      .k1
        mov     dx, C_FUZONLY - 2 * C_FUZ
.kf:    add     dx, C_FUZ
        dec     cl
        jnz     .kf
        cmp     dx, ax
        jae     .k1
        mov     ax, dx
.k1:    mov     dx, [dp_i]
        inc     dx
        cmp     bx, dx
        jne     .k2
        cmp     ax, C_UNK
        jbe     .k2
        mov     ax, C_UNK
.k2:    cmp     ax, C_INF
        je      .kn
        mov     si, [dp_i]
        shl     si, 1
        add     ax, [dcost + si]
        cmp     ax, [dcost + di]
        jae     .kn
        mov     [dcost + di], ax
        mov     al, [dp_i]
        mov     [dprev + bx], al
.kn:    inc     bx
        jmp     short .kl
.in:    inc     word [dp_i]
        jmp     .il
.bt:    xor     cx, cx
        mov     bx, [dp_lim]
.b1:    cmp     bx, [dp_st]
        jbe     .rv
        mov     di, cx
        mov     [ends + di], bl
        inc     cx
        mov     bl, [dprev + bx]
        xor     bh, bh
        jmp     short .b1
.rv:    mov     [nends], cl
        xor     si, si
        mov     di, cx
        dec     di
.r1:    cmp     si, di
        jge     .x
        mov     al, [ends + si]
        xchg    al, [ends + di]
        mov     [ends + si], al
        inc     si
        dec     di
        jmp     short .r1
.x:     ret

cand_sort:
        mov     bx, 1
.ol:    cmp     bl, [ncand]
        jae     .x
        mov     [cs_i], bx
        mov     si, bx
        mov     cl, 6
        shl     si, cl
        add     si, ct
        mov     di, cbuf
        push    ds
        pop     es
        mov     cx, TXT
        rep     movsb
        mov     al, [cn + bx]
        mov     [cs_n], al
        shl     bx, 1
        mov     ax, [ccost + bx]
        mov     [cs_c], ax
        mov     bx, [cs_i]
.il:    or      bx, bx
        jz      .put
        mov     di, bx
        shl     di, 1
        mov     ax, [ccost + di - 2]
        cmp     ax, [cs_c]
        jbe     .put
        mov     [ccost + di], ax
        mov     al, [cn + bx - 1]
        mov     [cn + bx], al
        mov     di, bx
        mov     cl, 6
        shl     di, cl
        add     di, ct
        lea     si, [di - TXT]
        mov     cx, TXT
        rep     movsb
        dec     bx
        jmp     short .il
.put:   mov     al, [cs_n]
        mov     [cn + bx], al
        mov     di, bx
        shl     di, 1
        mov     ax, [cs_c]
        mov     [ccost + di], ax
        mov     di, bx
        mov     cl, 6
        shl     di, cl
        add     di, ct
        mov     si, cbuf
        mov     cx, TXT
        rep     movsb
        mov     bx, [cs_i]
        inc     bx
        jmp     .ol
.x:     ret

to_kata:
        push    ds
        pop     es
        mov     [tk_max], dx
        mov     bx, di
        add     cx, si
        mov     [tk_end], cx
.l:     cmp     si, [tk_end]
        jae     .x
        mov     al, [si]
        call    is_kana
        jc      .sj
        mov     ax, di
        sub     ax, bx
        add     ax, 2
        cmp     ax, [tk_max]
        ja      .er
        mov     byte [di], KT_KATA
        mov     dx, di
        add     di, 2
        xor     cx, cx
.k:     cmp     si, [tk_end]
        jae     .ke
        mov     al, [si]
        call    is_kana
        jc      .ke
        mov     ax, di
        sub     ax, bx
        cmp     ax, [tk_max]
        jae     .ke
        movsb
        inc     cx
        jmp     short .k
.ke:    xchg    dx, di
        mov     [di + 1], cl
        mov     di, dx
        jmp     short .l
.sj:    mov     ax, di
        sub     ax, bx
        add     ax, 2
        cmp     ax, [tk_max]
        ja      .er
        movsw
        jmp     short .l
.x:     mov     ax, di
        sub     ax, bx
        clc
        ret
.er:    stc
        ret

cand_front:
        mov     si, bx
        mov     cl, 6
        shl     si, cl
        add     si, ct
        mov     di, cbuf
        push    ds
        pop     es
        mov     cx, TXT
        rep     movsb
        mov     al, [cn + bx]
        mov     [cs_n], al
.l:     or      bx, bx
        jz      .p
        mov     al, [cn + bx - 1]
        mov     [cn + bx], al
        mov     di, bx
        mov     cl, 6
        shl     di, cl
        add     di, ct
        lea     si, [di - TXT]
        mov     cx, TXT
        rep     movsb
        dec     bx
        jmp     short .l
.p:     mov     al, [cs_n]
        mov     [cn], al
        mov     di, ct
        mov     si, cbuf
        mov     cx, TXT
        rep     movsb
        ret

learn_next:
        push    di
        mov     al, [lrn + bx]
        xor     ah, ah
        mov     di, bx
        add     di, ax
        mov     al, [lrn + di + 1]
        add     di, ax
        add     di, 2
        mov     ax, di
        pop     di
        ret

learn_apply:
        mov     [la_y], si
        mov     [la_n], cx
        xor     bx, bx
        xor     dx, dx
.c:     cmp     bx, [nlrn]
        jae     .r
        cmp     dx, LRNSZ / 4
        jae     .r
        mov     di, dx
        shl     di, 1
        mov     [loff + di], bx
        inc     dx
        call    learn_next
        mov     bx, ax
        jmp     short .c
.r:     or      dx, dx
        jz      .x
        dec     dx
        mov     di, dx
        shl     di, 1
        mov     bx, [loff + di]
        mov     al, [lrn + bx]
        xor     ah, ah
        cmp     ax, [la_n]
        jne     .r
        push    dx
        lea     di, [lrn + bx + 1]
        mov     si, [la_y]
        mov     cx, [la_n]
        push    ds
        pop     es
        repe    cmpsb
        jne     .rn
        mov     [la_t], di
        xor     bx, bx
.cl:    cmp     bl, [ncand]
        jae     .rn
        mov     si, [la_t]
        mov     al, [si]
        cmp     al, [cn + bx]
        jne     .cn
        inc     si
        mov     di, bx
        mov     cl, 6
        shl     di, cl
        add     di, ct
        mov     cl, al
        xor     ch, ch
        repe    cmpsb
        jne     .cn
        call    cand_front
        jmp     short .rn
.cn:    inc     bx
        jmp     short .cl
.rn:    pop     dx
        jmp     short .r
.x:     ret

learn_add:
        mov     ax, [la_n]
        add     ax, [la_tn]
        add     ax, 2
        mov     [la_sz], ax
        xor     bx, bx
.f:     cmp     bx, [nlrn]
        jae     .ins
        call    learn_next
        mov     dx, ax
        sub     ax, bx
        cmp     ax, [la_sz]
        jne     .fn
        mov     al, [lrn + bx]
        xor     ah, ah
        cmp     ax, [la_n]
        jne     .fn
        push    ds
        pop     es
        lea     di, [lrn + bx + 1]
        mov     si, [la_y]
        mov     cx, [la_n]
        repe    cmpsb
        jne     .fn
        inc     di
        mov     si, [la_t]
        mov     cx, [la_tn]
        repe    cmpsb
        jne     .fn
        lea     di, [lrn + bx]
        mov     si, dx
        add     si, lrn
        mov     cx, [nlrn]
        sub     cx, dx
        rep     movsb
        mov     ax, dx
        sub     ax, bx
        sub     [nlrn], ax
        jmp     short .ins
.fn:    mov     bx, dx
        jmp     short .f
.ins:   mov     ax, [la_sz]
        cmp     ax, LRNSZ
        ja      .x
.tr:    mov     ax, [nlrn]
        add     ax, [la_sz]
        cmp     ax, LRNSZ
        jbe     .mv
        xor     bx, bx
        xor     dx, dx
.tl:    cmp     bx, [nlrn]
        jae     .tc
        mov     dx, bx
        call    learn_next
        mov     bx, ax
        jmp     short .tl
.tc:    mov     [nlrn], dx
        jmp     short .tr
.mv:    push    ds
        pop     es
        std
        mov     si, lrn - 1
        add     si, [nlrn]
        mov     di, si
        add     di, [la_sz]
        mov     cx, [nlrn]
        rep     movsb
        cld
        mov     di, lrn
        mov     al, [la_n]
        stosb
        mov     si, [la_y]
        mov     cx, [la_n]
        rep     movsb
        mov     al, [la_tn]
        stosb
        mov     si, [la_t]
        mov     cx, [la_tn]
        rep     movsb
        mov     ax, [la_sz]
        add     [nlrn], ax
.x:     ret

seg_ptr:
        xor     ah, ah
        shl     ax, 1
        shl     ax, 1
        mov     bx, ax
        shl     ax, 1
        shl     ax, 1
        shl     ax, 1
        shl     ax, 1
        add     bx, ax
        add     bx, segs
        ret

seg_text:
        mov     al, [bx + SG_SEL]
        cmp     al, [ncand]
        jae     .x
        xor     ah, ah
        mov     si, ax
        mov     cl, [cn + si]
        mov     [bx + SG_NT], cl
        xor     ch, ch
        mov     cl, 6
        shl     si, cl
        add     si, ct
        mov     cl, [bx + SG_NT]
        lea     di, [bx + SG_T]
        push    ds
        pop     es
        rep     movsb
.x:     ret

build_list:
        call    seg_ptr
        mov     [bl_s], bx
        mov     byte [ncand], 0
        mov     al, [bx + SG_ST]
        xor     ah, ah
        mov     [sc_st], ax
        mov     si, ax
        mov     al, [ybuf + si]
        call    is_kana
        jc      .nk
        mov     bx, [sc_st]
        call    kana_lim
        mov     [sc_lim], bx
        mov     bx, [bl_s]
        mov     al, [bx + SG_LEN]
        xor     ah, ah
        mov     [sc_L], ax
        call    scan
        call    cand_sort
.nk:    mov     bx, [bl_s]
        mov     al, [bx + SG_LEN]
        xor     ah, ah
        mov     [ca_tl], ax
        mov     word [ca_nl], 0
        mov     word [ca_cost], C_INF
        mov     [ca_txs], ds
        mov     al, [bx + SG_ST]
        xor     ah, ah
        add     ax, ybuf
        mov     [ca_txo], ax
        cmp     word [ca_tl], TXT
        ja      .k
        call    cand_add
.k:     mov     bx, [bl_s]
        mov     al, [bx + SG_ST]
        xor     ah, ah
        add     ax, ybuf
        mov     si, ax
        mov     cl, [bx + SG_LEN]
        xor     ch, ch
        mov     di, kbuf
        mov     dx, TXT
        call    to_kata
        jc      .l
        or      ax, ax
        jz      .l
        mov     [ca_tl], ax
        mov     word [ca_txo], kbuf
        mov     [ca_txs], ds
        call    cand_add
.l:     mov     bx, [bl_s]
        mov     al, [bx + SG_ST]
        xor     ah, ah
        add     ax, ybuf
        mov     si, ax
        mov     cl, [bx + SG_LEN]
        xor     ch, ch
        call    learn_apply
        mov     bx, [bl_s]
        mov     al, [bx + SG_SEL]
        cmp     al, [ncand]
        jb      .x
        mov     byte [bx + SG_SEL], 0
.x:     ret

resegment:
        mov     [rs_pos], bx
        mov     [nseg], al
        mov     byte [nends], 0
        mov     byte [rs_k], 0
.l:     mov     bx, [rs_pos]
        cmp     bl, [ny]
        jae     .d
        cmp     byte [nseg], MAXSEG
        jae     .d
        mov     al, [rs_k]
        cmp     al, [nends]
        jae     .n1
        xor     ah, ah
        mov     si, ax
        mov     al, [ends + si]
        sub     al, bl
        inc     byte [rs_k]
        jmp     short .len
.n1:    mov     al, [ybuf + bx]
        call    is_kana
        jnc     .dp
        xor     ax, ax
.nk:    mov     si, bx
        add     si, ax
        mov     dx, si
        cmp     dl, [ny]
        jae     .len
        push    ax
        mov     al, [ybuf + si]
        call    is_kana
        pop     ax
        jnc     .len
        add     al, 2
        jmp     short .nk
.dp:    mov     [dp_st], bx
        call    kana_lim
        mov     [dp_lim], bx
        call    dp_run
        mov     byte [rs_k], 1
        mov     al, [ends]
        sub     al, [rs_pos]
.len:   cmp     byte [nseg], MAXSEG - 1
        jne     .ln
        mov     al, [ny]
        sub     al, [rs_pos]
.ln:    mov     [rs_len], al
        mov     al, [nseg]
        call    seg_ptr
        mov     al, [rs_pos]
        mov     [bx + SG_ST], al
        mov     al, [rs_len]
        mov     [bx + SG_LEN], al
        mov     byte [bx + SG_SEL], 0
        mov     [rs_s], bx
        mov     al, [nseg]
        call    build_list
        mov     bx, [rs_s]
        call    seg_text
        inc     byte [nseg]
        mov     al, [rs_len]
        xor     ah, ah
        add     [rs_pos], ax
        jmp     .l
.d:     mov     al, [focus]
        cmp     al, [nseg]
        jb      .f
        mov     al, [nseg]
        dec     al
        mov     [focus], al
.f:     mov     al, [focus]
        jmp     build_list

text_out:
        push    ds
        pop     es
        mov     [to_base], di
        add     dx, di
        mov     [to_lim], dx
        add     cx, si
        mov     [to_end], cx
.l:     cmp     si, [to_end]
        jae     .x
        lodsb
        cmp     al, KT_RAW
        jne     .k
        lodsb
        mov     cl, al
        xor     ch, ch
        mov     ax, di
        add     ax, cx
        cmp     ax, [to_lim]
        ja      .er
        rep     movsb
        jmp     short .l
.k:     cmp     al, KT_KATA
        jne     .h
        lodsb
        mov     cl, al
        xor     ch, ch
.kl:    jcxz    .l
        lodsb
        call    kana_kata
        call    .put2
        jc      .er
        dec     cx
        jmp     short .kl
.h:     call    is_kana
        jc      .s
        call    kana_hira
        call    .put2
        jc      .er
        jmp     short .l
.s:     mov     ah, al
        lodsb
        xchg    al, ah
        call    .put2
        jc      .er
        jmp     short .l
.x:     mov     ax, di
        sub     ax, [to_base]
        clc
        ret
.er:    stc
        ret
.put2:  push    ax
        mov     ax, di
        add     ax, 2
        cmp     ax, [to_lim]
        pop     ax
        ja      .pe
        stosw
        clc
        ret
.pe:    stc
        ret

kana_hira:
        cmp     al, K_CHO
        je      kana_cho
        cmp     al, K_VU
        je      kana_vu
        add     al, 9Eh
        mov     ah, al
        mov     al, 82h
        ret
kana_cho:
        mov     ax, 5B81h
        ret
kana_vu:
        mov     ax, 9483h
        ret

kana_kata:
        cmp     al, K_CHO
        je      kana_cho
        cmp     al, K_VU
        je      kana_vu
        add     al, 3Fh
        cmp     al, 7Fh
        jb      .s
        inc     al
.s:     mov     ah, al
        mov     al, 83h
        ret

clear:
        xor     al, al
        mov     [nroma], al
        mov     [ny], al
        mov     [nraw], al
        mov     [conv], al
        mov     [nseg], al
        mov     [focus], al
        mov     [ncand], al
        ret

out_put:
        mov     di, [outn]
        mov     dx, OUTSZ
        sub     dx, di
        add     di, outq
        call    text_out
        jc      .x
        add     [outn], ax
.x:     ret

commit:
        cmp     byte [conv], 0
        jne     .cv
        call    roma_flush
        mov     si, ybuf
        mov     cl, [ny]
        xor     ch, ch
        call    out_put
        jmp     clear
.cv:    mov     byte [cm_i], 0
.l:     mov     al, [cm_i]
        cmp     al, [nseg]
        jae     .d
        call    seg_ptr
        mov     [cm_s], bx
        lea     si, [bx + SG_T]
        mov     cl, [bx + SG_NT]
        xor     ch, ch
        call    out_put
        mov     bx, [cm_s]
        cmp     byte [bx + SG_SEL], 0
        je      .n
        mov     al, [bx + SG_ST]
        xor     ah, ah
        mov     si, ax
        mov     al, [ybuf + si]
        call    is_kana
        jc      .n
        add     si, ybuf
        mov     [la_y], si
        mov     al, [bx + SG_LEN]
        xor     ah, ah
        mov     [la_n], ax
        lea     ax, [bx + SG_T]
        mov     [la_t], ax
        mov     al, [bx + SG_NT]
        xor     ah, ah
        mov     [la_tn], ax
        call    learn_add
.n:     inc     byte [cm_i]
        jmp     short .l
.d:     jmp     clear

transform:
        mov     [tf_s], bx
        mov     [tf_key], ax
        mov     al, [bx + SG_ST]
        xor     ah, ah
        add     ax, ybuf
        mov     [tf_y], ax
        mov     al, [bx + SG_LEN]
        xor     ah, ah
        mov     [tf_n], ax
        mov     word [tf_r], 0
        mov     ax, [tf_key]
        cmp     ax, KK_F6
        jne     .f7
        mov     cx, [tf_n]
        cmp     cx, TXT
        ja      .x
        mov     si, [tf_y]
        lea     di, [bx + SG_T]
        push    ds
        pop     es
        mov     [tf_r], cx
        rep     movsb
        jmp     .x
.f7:    cmp     ax, KK_F7
        jne     .f8
        mov     si, [tf_y]
        mov     cx, [tf_n]
        lea     di, [bx + SG_T]
        mov     dx, TXT
        call    to_kata
        jc      .x
        mov     [tf_r], ax
        jmp     short .x
.f8:    cmp     ax, KK_F8
        jne     .f9
        call    to_hkata
        jmp     short .x
.f9:    cmp     byte [nseg], 1
        jne     .x
        mov     cl, [nraw]
        xor     ch, ch
        or      cl, cl
        jz      .x
        cmp     cl, 0FFh
        je      .x
        lea     di, [bx + SG_T]
        mov     si, raw
        cmp     ax, KK_F9
        jne     .f10
        cmp     cx, TXT / 2
        ja      .x
        mov     ax, cx
        shl     ax, 1
        mov     [tf_r], ax
.fw:    lodsb
        sub     al, 20h
        xor     ah, ah
        shl     ax, 1
        mov     bx, ax
        mov     ax, [KT_fw + bx]
        mov     [di], ax
        add     di, 2
        loop    .fw
        jmp     short .x
.f10:   cmp     ax, KK_F10
        jne     .x
        cmp     cx, TXT - 2
        ja      .x
        mov     byte [di], KT_RAW
        mov     [di + 1], cl
        add     di, 2
        mov     ax, cx
        add     ax, 2
        mov     [tf_r], ax
        push    ds
        pop     es
        rep     movsb
.x:     mov     ax, [tf_r]
        or      ax, ax
        jz      .r
        mov     bx, [tf_s]
        mov     [bx + SG_NT], al
        mov     byte [ncand], 0
.r:     ret

to_hkata:
        mov     bx, [tf_s]
        lea     di, [bx + SG_T + 2]
        mov     si, [tf_y]
        mov     cx, [tf_n]
        add     cx, si
        mov     [to_end], cx
        lea     ax, [bx + SG_T + TXT]
        mov     [to_lim], ax
.l:     cmp     si, [to_end]
        jae     .d
        mov     al, [si]
        call    is_kana
        jc      .s
        inc     si
        xor     ah, ah
        mov     bx, ax
        shl     bx, 1
        mov     ax, [KT_hkrev + bx]
        lea     cx, [di + 2]
        cmp     cx, [to_lim]
        ja      .ov
        mov     [di], al
        inc     di
        or      ah, ah
        jz      .l
        mov     [di], ah
        inc     di
        jmp     short .l
.s:     mov     ax, [si]
        add     si, 2
        mov     bx, KT_hk
        mov     cx, 5
        mov     dl, 0A1h
.p:     cmp     ax, [bx + 1]
        je      .pf
        add     bx, 3
        inc     dl
        loop    .p
        lea     cx, [di + 2]
        cmp     cx, [to_lim]
        ja      .ov
        mov     [di], ax
        add     di, 2
        jmp     short .l
.pf:    cmp     di, [to_lim]
        jae     .ov
        mov     [di], dl
        inc     di
        jmp     short .l
.ov:    mov     word [tf_r], 0
        ret
.d:     mov     bx, [tf_s]
        lea     ax, [bx + SG_T + 2]
        sub     di, ax
        mov     byte [bx + SG_T], KT_RAW
        mov     ax, di
        mov     [bx + SG_T + 1], al
        add     ax, 2
        mov     [tf_r], ax
        ret

; ---- keys: AX = key -> AX = 1 used / 0 not

key_input:
        mov     [ki_key], ax
        call    kke_busy
        jnz     .busy
        mov     byte [alpha], 0
        mov     ax, [ki_key]
        cmp     ax, 21h
        jb      .nk
        cmp     ax, 7Eh
        ja      .nk
        mov     [raw], al
        mov     byte [nraw], 1
        call    ch_feed
        jmp     .used
.nk:    cmp     ax, 0A1h
        jb      .pass
        cmp     ax, 0DFh
        ja      .pass
        mov     byte [nraw], 0FFh
        call    hk_feed
        jmp     .used
.pass:  xor     ax, ax
        ret
.busy:  mov     ax, [ki_key]
        cmp     ax, 21h
        jb      .b1
        cmp     ax, 7Eh
        ja      .b1
        mov     bl, [nraw]
        cmp     bl, 0FFh
        je      .rf
        cmp     bl, MAXY
        jae     .rf
        xor     bh, bh
        mov     [raw + bx], al
        inc     byte [nraw]
.rf:    call    ch_feed
        jmp     .used
.b1:    cmp     ax, 0A1h
        jb      .b2
        cmp     ax, 0DFh
        ja      .b2
        push    ax
        call    roma_flush
        pop     ax
        mov     byte [nraw], 0FFh
        call    hk_feed
        jmp     .used
.b2:    cmp     ax, 20h
        jne     .b3
        call    roma_flush
        cmp     byte [ny], 0
        je      .used
        mov     byte [conv], 1
        mov     byte [focus], 0
        xor     al, al
        xor     bx, bx
        call    resegment
        jmp     .used
.b3:    cmp     ax, KK_ENTER
        jne     .b4
        call    commit
        jmp     .used
.b4:    cmp     ax, KK_BS
        jne     .b5
        cmp     byte [nroma], 0
        je      .bsy
        dec     byte [nroma]
        mov     al, [nraw]
        cmp     al, 0FFh
        je      .used
        or      al, al
        jz      .used
        dec     byte [nraw]
        jmp     .used
.bsy:   cmp     byte [ny], 0
        je      .used
        xor     bx, bx
        xor     dx, dx
.bl:    cmp     bl, [ny]
        jae     .bd
        mov     dx, bx
        mov     al, [ybuf + bx]
        inc     bx
        call    is_kana
        jnc     .bl
        inc     bx
        jmp     short .bl
.bd:    mov     [ny], dl
        mov     byte [nraw], 0FFh
        jmp     .used
.b5:    cmp     ax, KK_ESC
        jne     .b6
        call    clear
        jmp     .used
.b6:    cmp     ax, KK_F6
        jb      .used
        cmp     ax, KK_F10
        ja      .used
        call    roma_flush
        cmp     byte [ny], 0
        je      .used
        mov     byte [conv], 1
        mov     byte [focus], 0
        mov     byte [nseg], 1
        mov     bx, segs
        mov     byte [bx + SG_ST], 0
        mov     al, [ny]
        mov     [bx + SG_LEN], al
        mov     byte [bx + SG_SEL], 0
        mov     byte [bx + SG_NT], 0
        mov     ax, [ki_key]
        call    transform
        mov     bx, segs
        cmp     byte [bx + SG_NT], 0
        jne     .used
        xor     al, al
        call    build_list
        mov     bx, segs
        call    seg_text
.used:  mov     ax, 1
        ret

kke_busy:
        mov     al, [ny]
        or      al, [nroma]
        ret

seg_step:
        mov     al, [ybuf + bx]
        call    is_kana
        mov     al, 1
        jnc     .x
        inc     al
.x:     ret

kke_key:
        cmp     byte [conv], 0
        jne     .cv
        jmp     key_input
.cv:    mov     [ki_key], ax
        mov     al, [focus]
        call    seg_ptr
        mov     [kk_f], bx
        mov     ax, [ki_key]
        cmp     ax, 21h
        jb      .k1
        cmp     ax, 7Eh
        jbe     .ci
.k1:    cmp     ax, 0A1h
        jb      .k2
        cmp     ax, 0DFh
        ja      .k2
.ci:    call    commit
        mov     ax, [ki_key]
        jmp     key_input
.k2:    cmp     ax, 20h
        je      .nx
        cmp     ax, KK_DOWN
        jne     .k3
.nx:    mov     bx, [kk_f]
        cmp     byte [ncand], 0
        jne     .nx1
        mov     al, [focus]
        call    build_list
        mov     bx, [kk_f]
        mov     byte [bx + SG_SEL], 0
        jmp     short .st
.nx1:   mov     al, [bx + SG_SEL]
        inc     al
        cmp     al, [ncand]
        jb      .nx2
        xor     al, al
.nx2:   mov     [bx + SG_SEL], al
.st:    mov     bx, [kk_f]
        call    seg_text
        jmp     .used
.k3:    cmp     ax, KK_UP
        jne     .k4
        mov     bx, [kk_f]
        cmp     byte [ncand], 0
        jne     .up1
        mov     al, [focus]
        call    build_list
        mov     bx, [kk_f]
        mov     byte [bx + SG_SEL], 0
        jmp     short .st
.up1:   mov     al, [bx + SG_SEL]
        or      al, al
        jnz     .up2
        mov     al, [ncand]
.up2:   dec     al
        mov     [bx + SG_SEL], al
        jmp     short .st
.k4:    cmp     ax, KK_LEFT
        jne     .k5
        mov     bx, [kk_f]
        mov     dl, [bx + SG_ST]
        xor     dh, dh
        mov     bx, dx
        call    seg_step
        mov     bx, [kk_f]
        cmp     [bx + SG_LEN], al
        jbe     .used
        mov     cl, [bx + SG_LEN]
        xor     ch, ch
        add     cx, dx
        mov     bx, dx
        mov     si, dx
.lf:    cmp     bx, cx
        jae     .lfd
        mov     si, bx
        call    seg_step
        xor     ah, ah
        add     bx, ax
        jmp     short .lf
.lfd:   mov     bx, [kk_f]
        sub     si, dx
        mov     ax, si
        mov     [bx + SG_LEN], al
        jmp     short .rsz
.k5:    cmp     ax, KK_RIGHT
        jne     .k6
        mov     bx, [kk_f]
        mov     al, [bx + SG_ST]
        add     al, [bx + SG_LEN]
        cmp     al, [ny]
        jae     .used
        xor     ah, ah
        push    bx
        mov     bx, ax
        call    seg_step
        pop     bx
        add     [bx + SG_LEN], al
.rsz:   mov     bx, [kk_f]
        mov     byte [bx + SG_SEL], 0
        mov     al, [focus]
        call    build_list
        mov     bx, [kk_f]
        call    seg_text
        mov     bx, [kk_f]
        mov     al, [bx + SG_ST]
        add     al, [bx + SG_LEN]
        xor     ah, ah
        mov     bx, ax
        mov     al, [focus]
        inc     al
        call    resegment
        mov     bx, [kk_f]
        call    seg_text
        jmp     .used
.k6:    cmp     ax, KK_TAB
        jne     .k7
        mov     al, [focus]
        inc     al
        cmp     al, [nseg]
        jb      .tb
        xor     al, al
.tb:    mov     [focus], al
        call    build_list
        jmp     .used
.k7:    cmp     ax, KK_ENTER
        jne     .k8
        call    commit
        jmp     .used
.k8:    cmp     ax, KK_BS
        je      .back
        cmp     ax, KK_ESC
        jne     .k9
.back:  xor     al, al
        mov     [conv], al
        mov     [nseg], al
        mov     [ncand], al
        jmp     .used
.k9:    cmp     ax, KK_F6
        jb      .used
        cmp     ax, KK_F10
        ja      .used
        mov     bx, [kk_f]
        call    transform
.used:  mov     ax, 1
        ret

; ---- the preedit as Shift_JIS with attributes (0 input, 1 converted, 2 focus) -> dtxt dattr dn dcur

kke_disp:
        mov     word [dn], 0
        mov     word [dcur], 0
        cmp     byte [conv], 0
        jne     .cv
        mov     si, ybuf
        mov     cl, [ny]
        xor     ch, ch
        mov     di, dtxt
        mov     dx, DISP
        call    text_out
        jc      .r0
        mov     [dn], ax
.r0:    mov     di, [dn]
        mov     cl, [nroma]
        xor     ch, ch
        xor     si, si
.rl:    jcxz    .ra
        cmp     di, DISP
        jae     .ra
        mov     al, [roma + si]
        mov     [dtxt + di], al
        inc     si
        inc     di
        dec     cx
        jmp     short .rl
.ra:    mov     [dn], di
        mov     [dcur], di
        mov     cx, di
        mov     di, dattr
        push    ds
        pop     es
        xor     al, al
        rep     stosb
        ret
.cv:    mov     byte [dp_i], 0
.sl:    mov     al, [dp_i]
        cmp     al, [nseg]
        jae     .x
        call    seg_ptr
        lea     si, [bx + SG_T]
        mov     cl, [bx + SG_NT]
        xor     ch, ch
        mov     di, [dn]
        mov     dx, DISP
        sub     dx, di
        add     di, dtxt
        call    text_out
        jc      .x
        mov     cx, ax
        mov     al, [dp_i]
        cmp     al, [focus]
        mov     al, 1
        jne     .a
        mov     bx, [dn]
        mov     [dcur], bx
        inc     al
.a:     mov     di, [dn]
        add     [dn], cx
        add     di, dattr
        push    ds
        pop     es
        rep     stosb
        inc     byte [dp_i]
        jmp     short .sl
.x:     ret

kke_init:
        push    es
        push    ds
        pop     es
        mov     di, eng_v0
        mov     cx, eng_v1 - eng_v0
        xor     al, al
        rep     stosb
        pop     es
        ret

        section .bss
dic_seg         resw    1
dic_cseg        resw    1
dic_eseg        resw    1
dic_eblk        resw    1
dic_nblk        resw    1
eng_v0:
df_r            resw    1
df_n            resw    1
df_a            resw    1
df_b            resw    1
df_k            resw    1
df_cl           resb    1
df_cur          resb    16
tmpb            resb    1
tmpw            resb    2
ybuf            resb    MAXY + 2
ny              resb    1
roma            resb    6
nroma           resb    1
alpha           resb    1
raw             resb    MAXY
nraw            resb    1
conv            resb    1
nseg            resb    1
focus           resb    1
ncand           resb    1
segs            resb    SGSZ * MAXSEG
cn              resb    MAXC
ct              resb    MAXC * TXT
ccost           resw    MAXC
outq            resb    OUTSZ
outn            resw    1
lrn             resb    LRNSZ
nlrn            resw    1
loff            resw    LRNSZ / 4
rc_r            resw    1
rc_from         resw    1
rc_lim          resw    1
rc_pos          resw    1
rc_cnt          resw    1
rc_mode         resb    1
rvbuf           resb    MAXY + 1
rbuf            resb    MAXY + 1
r2buf           resb    MAXY + 1
ca_txo          resw    1
ca_txs          resw    1
ca_tl           resw    1
ca_tail         resw    1
ca_nl           resw    1
ca_cost         resw    1
ca_n            resw    1
sc_st           resw    1
sc_lim          resw    1
sc_L            resw    1
sc_ec           resw    1
sc_p            resw    1
sc_tl           resw    1
sc_txo          resw    1
sc_txs          resw    1
sc_hira         resw    1
sc_cb           resb    1
sc_wc           resb    1
sc_fq           resb    1
se_cnt          resb    1
se_list         resw    1
se_ie           resw    1
sn_cnt          resw    1
sn_seg          resw    1
sn_bx           resw    1
dp_st           resw    1
dp_lim          resw    1
dp_i            resw    1
dcost           resw    MAXY + 1
ecbuf           resw    MAXY + 1
dprev           resb    MAXY + 1
ends            resb    MAXY
nends           resb    1
cs_n            resb    1
cs_i            resw    1
cs_c            resw    1
cbuf            resb    TXT
kbuf            resb    TXT
tk_max          resw    1
tk_end          resw    1
la_y            resw    1
la_n            resw    1
la_t            resw    1
la_tn           resw    1
la_sz           resw    1
rs_pos          resw    1
rs_k            resb    1
rs_len          resb    1
rs_s            resw    1
bl_s            resw    1
to_base         resw    1
to_lim          resw    1
to_end          resw    1
cm_i            resb    1
cm_s            resw    1
tf_s            resw    1
tf_key          resw    1
tf_y            resw    1
tf_n            resw    1
tf_r            resw    1
ki_key          resw    1
kk_f            resw    1
dn              resw    1
dcur            resw    1
dtxt            resb    DISP
dattr           resb    DISP
eng_v1:
        section .text
