; FMCON - FM mode console of the shim (resident tail)
        db      'FM'                    ; (tailload checks it)

SBUF    equ     KN                      ; 128 bytes (KN of the text VRAM: not used with it): the command block for the routine: 3Fh, 8 padding, JSR $90C0, END (13 bytes), n, the n bytes
SMAX    equ     109

; ---- the init: the 6809 routine (3 sectors of the boot disk) into the sub CPU; [sok]; fmkey.asm (the next 2) to KEYM; [kok]
s_boot: push    ax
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
        mov     bx, CFGBUF              ; (a scratch buffer at the init)
        mov     ax, 0205h
%ifdef SEC1024
        mov     cx, 76 << 8 | 7         ; cylinder 76, head 1, sector 7 of the DOS geometry: the byte 3584 of the track
%elifdef SEC512
        mov     cx, 76 << 8 | 10        ; cylinder 76, head 1, sector 10 of 15
%else
        mov     cx, 75 << 8 | 1         ; cylinder 75, head 1, sector 1
%endif
        cmp     byte [uxor], 0
        je      .c
        mov     cx, 39 << 8 | 1         ; the 2D boot disk: cylinder 39, head 1, sector 1 (mkfm11dos --2d)
.c:     mov     dx, 0100h
        cmp     byte [bootu], 0
        je      .i
        mov     cx, 25                  ; the hard disk (fmboothd.asm): the sector 24
        mov     dx, 0080h
.i:     int     13h
        jc      .r
        mov     si, CFGBUF + 1536
        mov     di, KEYM
        mov     cx, 512
        rep     movsw
        mov     byte [kok], 1
        mov     si, CFGBUF              ; (the routine starts 2560 bytes into the extension)
        mov     bp, 90C0h
        mov     bx, str_englen
        call    sub_load
        jc      .r
        mov     byte [sok], 1
        mov     word [x10], s_pre10
.r:     pop     es
        pop     ds
        pop     bp
        pop     di
        pop     si
        pop     dx
        pop     cx
        pop     bx
        pop     ax
        ret

; ---- the text mode (INT 10h AH=0F3h, the init): AL = the mode; bit 3 = the FM mode (the wide configuration: always, and no DOS/V VRAM);
; bit 4 (BS) with bit 1: the Shift-JIS text by the sub ROM itself (FM-11BS / AD2 and later: PUT with Shift-JIS), not by the routines of the shim
m_set:  push    ax
        push    bx
        cmp     byte [cs:vcfg], 0
        jne     .c
        or      al, 8
        and     al, 1Bh
.c:     test    al, 8
        jz      .vram
        cmp     byte [cs:sok], 0
        je      .none
        cmp     byte [cs:kjbase + 1], 0
        je      .nb
        inc     byte [cs:inflush]
        push    ax
        call    kj_home
        pop     ax
        dec     byte [cs:inflush]
.nb:    call    s_sync
        call    s_rom
        push    ax
        push    dx
        mov     dx, 0FDA0h              ; the text and the graphic screen shown (the kanji are in the graphic screen)
        mov     al, 0Fh
        out     dx, al
        mov     dx, 0FD98h              ; the palette of the graphic screen: colour n for the plane value n (0 after a reset;
        xor     al, al                  ; the 8088 boot ROM sets it, the 6809 boot ROM does not)
.pal:   out     dx, al
        inc     dx
        inc     al
        cmp     al, 8
        jb      .pal
        pop     dx
        pop     ax
        call    v_chtab                ; the conversion of the single bytes; AH = the mode
        mov     [cs:vmode], ah
        mov     byte [cs:vdir], 1
        push    cx
        push    si
        push    di
        push    ds
        push    es
        push    cs
        pop     ds
        push    cs
        pop     es
        mov     si, s_ib                ; (SBUF is KN of the text VRAM mode: its head anew: TEST, JSR $90C0 (run), END)
        mov     di, SBUF
        mov     cx, 13
        cld
        rep movsb
        mov     byte [SBUF + 11], 0C0h
        mov     al, ah
        shr     al, 1
        and     al, 1                   ; the flags of fmstr: bit 0 = Shift-JIS
        mov     [s_ib + 14], al
        mov     si, s_ib                ; init: the attribute 07h, the flags
        mov     cl, 15
        test    byte [srom], 1
        jz      .i
        mov     si, s_rcl               ; the sub ROM: the attribute 07h, a clear screen with the graphic screen (the kanji)
        mov     cl, 5
.i:     call    subcmd
        pop     es
        pop     ds
        pop     di
        pop     si
        pop     cx
        mov     al, 0Ch                 ; a clear screen
        call    s_put
        call    s_sync
        jmp     short .x
.none:  mov     [cs:vmode], al          ; (no routine in the sub CPU: the wide configuration keeps the PUT console)
        jmp     short .x
.vram:  cmp     byte [cs:vdir], 0
        je      .v2
        push    ax                      ; back from the FM mode: its screen goes, the text VRAM is sent anew
        mov     al, 0Ch
        call    s_put
        call    s_sync
        pop     ax
        mov     byte [cs:vdir], 0
.v2:    call    s_rom
        mov     byte [cs:kjon], 0FFh    ; (v_mode then sets up the kanji drawing anew: the graphic screen is cleared)
        pop     bx
        pop     ax
        jmp     v_mode
.x:     pop     bx
        pop     ax
        ret

; ---- AL to the routine (all registers kept): the single bytes of the text through the table of the mode; the parameters of 11h/12h and the second
; bytes of Shift-JIS as they are
s_put:  push    ax
        push    bx
        inc     byte [cs:sbusy]
        cmp     byte [cs:sst], 0
        je      .n
        dec     byte [cs:sst]
        jmp     short .a
.n:     cmp     byte [cs:slit], 0
        jne     .lit
        cmp     al, 20h
        jae     .txt
        cmp     al, 10h
        jne     .c1
        mov     byte [cs:slit], 1
        jmp     short .a
.c1:    mov     bl, 1
        cmp     al, 11h
        je      .st
        inc     bl
        cmp     al, 12h
        jne     .a
.st:    mov     [cs:sst], bl
        jmp     short .a
.txt:   test    byte [cs:vmode], 2
        jz      .tr
        cmp     al, 81h
        jb      .tr
        cmp     al, 9Fh
        jbe     .ld
        cmp     al, 0E0h
        jb      .tr
        cmp     al, 0FCh
        ja      .tr
.ld:    mov     byte [cs:sst], 1
        jmp     short .a
.lit:   mov     byte [cs:slit], 0
.tr:    mov     bx, [cs:chtabp]
        cs xlatb
        test    byte [cs:srom], 1
        jz      .a
        cmp     al, 20h
        jb      .d
        cmp     al, 7Fh
        jb      .a
.d:     push    ax                      ; the sub ROM: 13h 1 c writes c as it is (no control, no Shift-JIS lead)
        mov     al, 13h
        call    s_add
        mov     al, 1
        call    s_add
        pop     ax
.a:     call    s_add
        dec     byte [cs:sbusy]
        pop     bx
        pop     ax
        ret

s_add:  mov     bx, [cs:sbn]
        mov     [cs:SBUF + 14 + bx], al
        inc     bx
        mov     [cs:sbn], bx
        cmp     bx, SMAX
        jb      .r
        call    s_flush
.r:     ret

; the kept bytes to the routine (lost when the sub CPU does not answer)
s_flush:
        cmp     word [cs:sbn], 0
        je      .r
        push    ax
        push    cx
        push    si
        push    ds
        push    cs
        pop     ds
        mov     ax, [sbn]
        mov     [SBUF + 13], al
        mov     cx, ax
        add     cx, 14
        mov     si, SBUF
        test    byte [srom], 1
        jz      .t
        mov     byte [SBUF + 12], 3     ; the sub ROM: PUT, n, the bytes
        add     si, 12
        sub     cx, 12
.t:     call    subcmd
        mov     word [sbn], 0
        mov     byte [sdirty], 1
        pop     ds
        pop     si
        pop     cx
        pop     ax
.r:     ret

; the output so far to the screen, the cursor of the sub ROM to where the routine left it (PUT SBA); not while the shim talks to the sub CPU
s_sync: cmp     byte [cs:sbusy], 0
        jne     .r
        cmp     byte [cs:subbusy], 0
        jne     .r
        inc     byte [cs:sbusy]
        call    s_flush
        cmp     byte [cs:sdirty], 0
        je      .x
        mov     byte [cs:sdirty], 0
        inc     byte [cs:subbusy]
        push    ax
        push    dx
        call    subhalt                 ; (after the routine: its cursor is at the shared RAM +7Eh, +7Fh)
        jc      .rel
        mov     dx, SHRAM + 7Eh
        test    byte [cs:srom], 1
        jz      .rd
        mov     dx, SHRAM + 2           ; the sub ROM: the console information (0Ah) has the cursor at +3, +4
        mov     al, 0Ah
        out     dx, al
        mov     dx, SUBCTL
        mov     al, 2
        out     dx, al
        call    subhalt
        jc      .rel
        mov     dx, SHRAM + 3
.rd:    in      al, dx
        mov     [cs:scur], al
        inc     dx
        in      al, dx
        mov     [cs:scur + 1], al
        test    byte [cs:srom], 1
        jnz     .rel
        mov     dx, SHRAM               ; PUT 12h x y
        mov     al, 0
        out     dx, al
        inc     dx
        out     dx, al
        inc     dx
        mov     al, 3
        out     dx, al
        inc     dx
        out     dx, al
        inc     dx
        mov     al, 12h
        out     dx, al
        inc     dx
        mov     al, [cs:scur]
        out     dx, al
        inc     dx
        mov     al, [cs:scur + 1]
        out     dx, al
.rel:   mov     dx, SUBCTL
        mov     al, 2
        out     dx, al
        pop     dx
        pop     ax
        dec     byte [cs:subbusy]
.x:     dec     byte [cs:sbusy]
.r:     ret

; the sub ROM for the mode AL -> [srom]: bit 0 = the Shift-JIS text by the sub ROM (BS with Shift-JIS: its command 37h, M = 0FFh / 0), bit 1 =
; with the text VRAM (the console flag bit 13 (0Fh / 0Eh 0Dh): no wrap at the right end); sent when they change (an old sub ROM never gets them)
s_rom:  push    ax
        push    cx
        push    si
        push    ds
        push    cs
        pop     ds
        mov     ah, al
        and     al, 12h
        cmp     al, 12h
        mov     al, 0
        jne     .s
        inc     ax
        test    ah, 8
        jnz     .s
        mov     al, 3
.s:     mov     ah, al
        xchg    ah, [srom]
        xor     ah, al                  ; AH = the bits that change
        jz      .r
        mov     si, s_c02               ; 02h 0 07h: clear all, the display start back to 0 (the LF of BS moves it)
        mov     cx, 3
        call    subcmd
        test    ah, 1
        jz      .w
        mov     si, s_c37
        mov     byte [si + 1], 0
        test    al, 1
        jz      .m
        dec     byte [si + 1]
.m:     mov     cx, 4
        call    subcmd
.w:     test    ah, 2
        jz      .r
        mov     si, s_cwr
        mov     byte [si], 0Eh
        test    al, 2
        jz      .f
        inc     byte [si]
.f:     mov     cx, 2
        call    subcmd
.r:     pop     ds
        pop     si
        pop     cx
        pop     ax
        ret

; ---- the text VRAM by the sub ROM (from v_flush, [srom] bit 0): the cells from BP (CX, unlike PREV), widened to whole Shift-JIS pairs (new or
; old), as PUT 12h x y (the start of the run and of each row), 11h a (the attribute changes), the characters (s_put); PREV gets them.
; DS = the text VRAM, ES = CS; BP -> the cell after them
vb_run: mov     dl, 80
.b:     mov     ax, bp                  ; back while the cell before is a lead byte
        div     dl
        or      ah, ah
        jz      .e
        mov     si, bp
        dec     si
        call    vb_ld
        jnc     .e
        dec     bp
        inc     cx
        jmp     .b
.e:     mov     si, bp                  ; on while the last cell is a lead byte
        add     si, cx
        dec     si
        mov     ax, si
        div     dl
        cmp     ah, 79
        je      .go
        call    vb_ld
        jnc     .go
        inc     cx
        jmp     .e
.go:    mov     byte [cs:vsentc], 0FFh  ; (the cursor is sent again)
        mov     byte [cs:vbat], 0FFh
        mov     di, bp
        mov     ax, bp
        div     dl
        mov     dh, ah                  ; DH = the column
.l:     cmp     bp, di
        je      .p
        or      dh, dh
        jnz     .np
.p:     mov     ax, bp
        div     dl
        push    ax
        mov     al, 12h
        call    s_put
        pop     ax
        xchg    al, ah
        call    s_put
        xchg    al, ah
        call    s_put
.np:    mov     si, bp
        shl     si, 1
        mov     ax, [si]
        mov     [cs:si + PREV], ax
        push    ax
        mov     al, ah
        mov     bx, attab
        cs xlatb
        cmp     al, [cs:vbat]
        je      .sa
        mov     [cs:vbat], al
        push    ax
        mov     al, 11h
        call    s_put
        pop     ax
        call    s_put
.sa:    pop     ax
        call    kj_lead
        jnc     .sg
        cmp     dh, 79
        je      .lit
        push    ax
        mov     al, [si + 2]
        call    kj_trail
        pop     ax
        jnc     .lit
        call    s_put                   ; a pair: the second byte as it is
        inc     bp
        inc     dh
        dec     cx
        mov     ax, [si + 2]
        mov     [cs:si + 2 + PREV], ax
        jmp     short .o
.sg:    cmp     al, 20h
        jae     .o
.lit:   mov     byte [cs:slit], 1       ; a single cell (the table of the mode; 13h 1 c for the codes that are not text)
.o:     call    s_put
        inc     bp
        inc     dh
        cmp     dh, 80
        jb      .o2
        xor     dh, dh
.o2:    dec     cx
        jz      .x
        jmp     .l
.x:     jmp     s_flush
; SI = a cell -> CF = its character, new or old (PREV), is a Shift-JIS lead byte
vb_ld:  shl     si, 1
        mov     al, [si]
        call    kj_lead
        jc      .r
        mov     al, [cs:si + PREV]
        jmp     kj_lead
.r:     ret

; v_applyhint after PREV moved (DS = ES = CS, DI -> the rows that come in (in PREV), CX = 0, AL = rows that move, BL = the first destination row, BH = columns, DL = source - destination, DH = step).
; BS (the whole screen): the sub ROM scrolls (0Bh 1Eh: home, up = the bottom row; LF per line: its fast scroll, the display start moves, s_rom
; puts it back) and on to the end of v_applyhint.  EX with Shift-JIS: the graphic screen stays, so a row that had kanji drawn is erased (02 0 r 80)
; and its PREV, or the PREV of a row that gets kanji from below, becomes FFFFh (sent again); then back for the copy of the text
vb_scr: cmp     byte [srom], 3
        jne     .ex
        pop     ax
        add     di, PREV
        mov     al, 80
        mul     dl
        xchg    cx, ax
        dec     ax
        rep stosw                       ; PREV of the rows that come in: FFFFh (sent again, and the cursor with them)
        mov     al, 0Bh
        call    s_add
        mov     al, 1Eh
        call    s_add
.l:     mov     al, 0Ah
        call    s_add
        dec     dl
        jnz     .l
        call    s_flush
        jmp     v_applyhint.done
.ex:    cmp     byte [kjon], 0
        je      .r
        mov     ch, bh
        mov     cl, al
        add     al, dl
        cmp     al, 25
        jne     .k
        or      bl, bl
        jnz     .k
        cmp     ch, 80
        je      .hw
.k:     mov     al, bl
        add     al, dl
        cbw
        xchg    si, ax
        xor     bh, bh
        mov     ah, [krf + si]
        cmp     ch, 80
        jne     .e
        or      ah, ah
        jz      .e
        mov     [krf + bx], ah
        mov     al, 4
        call    kj_b
        mov     ax, si
        call    kj_b
        mov     al, bl
        call    kj_b
        jmp     short .q
.e:     xor     al, al
        xchg    al, [krf + bx]
        or      ah, al
        or      al, al
        jz      .f
        mov     al, 2
        call    kj_b
        xor     al, al
        call    kj_b
        mov     al, bl
        call    kj_b
        mov     al, 80
        call    kj_b
.f:     cmp     ch, 80
        je      .q
        or      ah, ah
        jz      .q
        mov     al, 160
        mul     bl
        add     ax, PREV
        xchg    di, ax
        push    cx
        mov     cx, 80
        mov     ax, 0FFFFh
        rep stosw
        pop     cx
.q:     call    kj_room
        add     bl, dh
        dec     cl
        jnz     .k
        jmp     kj_flush
.r:     ret
.hw:    mov     bx, 25
        sub     bl, dl
.b:     cmp     byte [krf + bx], 0
        je      .n
        mov     al, 160
        mul     bl
        add     ax, PREV
        xchg    di, ax
        mov     cx, 80
        mov     ax, 0FFFFh
        rep stosw
.n:     inc     bx
        cmp     bl, 25
        jb      .b
        mov     al, dl
        cbw
        mov     di, krf
        mov     si, di
        add     si, ax
        mov     cx, 25
        sub     cx, ax
        rep movsb
        xchg    cx, ax
        rep stosb
        mov     al, 5
        mul     dl
        mov     ah, al
        xor     al, al
        add     ax, [kjbase]
        and     ah, 7Fh
        mov     al, dl
        jmp     kj_scr

; ---- the INT 10h of the text VRAM (int10) comes here first: the FM mode goes to int10w, AH=01h to v_ctype, AH=03h is answered here (with the shape
; of AH=01h), the rest back
s_pre10:
        cmp     byte [cs:vdir], 0
        je      .v
        jmp     int10w
.v:     cmp     ah, 0Eh
        je      .t
        cmp     ah, 1
        je      v_ctype
        cmp     ah, 3
        je      .c3
        cmp     ah, 0F7h
        je      .c7
.t:     jmp     int10_c
.c7:    push    cs                      ; AH=0F7h: ES:BX = the hook (far pointer, 0 = v_flush), DX = the offset of subbusy
        pop     es
        mov     bx, vhook
        mov     dx, subbusy
        iret
.c3:    mov     dh, [cs:vrow]
        mov     dl, [cs:vcol]
        xor     ax, ax
        push    ds
        mov     ds, ax
        mov     cx, [460h]              ; the cursor shape (BDA 40:60h)
        pop     ds
        iret

; ---- INT 10h AH=01h (every mode): the cursor shape CH, CL -> the CRTC of the sub CPU (R10 bits 5-6: 01 = no cursor, 10 = blinking, bits 0-4 the first
; raster; R11 the last raster; written with a MOVE to $AFEE/$AFEF); the rasters of an 8-line cell (CL < 8) are doubled for the 16-raster cell; BDA 40:60h
v_ctype:
        push    ax
        push    cx
        push    si
        push    ds
        push    es
        xor     ax, ax
        mov     es, ax
        mov     [es:460h], cx           ; (0040:0060)
        mov     al, ch
        and     al, 1Fh
        mov     ah, cl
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
.b:     or      al, 40h
        test    ch, 20h
        jz      .c
        xor     al, 60h                 ; (40h -> 20h: no cursor)
.c:     push    cs
        pop     ds
        mov     [s_crt + 1Fh], al
        mov     [s_crt + 21h], ah
        mov     si, s_crt
        mov     cx, 22h
        call    subcmd
        pop     es
        pop     ds
        pop     si
        pop     cx
        pop     ax
        iret

; ---- INT 10h in the FM mode: AH=02h the cursor (DL column, DH row), 03h the cursor -> DX (CX = the shape, BDA 40:60h), 0F6h ES:BX, CX bytes, 00h and 06h/07h AL=0
; a clear screen; the rest: int10w
s_int10:
        cmp     ah, 01h
        je      v_ctype
        cmp     ah, 02h
        jne     .n3
        push    ax
        mov     al, 12h
        call    s_put
        mov     al, dl
        call    s_put
        mov     al, dh
        call    s_put
        pop     ax
        iret
.n3:    cmp     ah, 00h                 ; AH=00h (a mode set), 06h/07h with AL=0 (CLS): a clear screen
        je      .cls
        cmp     ah, 06h
        je      .sc
        cmp     ah, 07h
        jne     .n4
.sc:    or      al, al
        jnz     .x
.cls:   push    ax
        mov     al, 0Ch
        call    s_put
        pop     ax
        iret
.n4:    cmp     ah, 03h
        jne     .n6
        call    s_sync
        mov     dx, [cs:scur]
        push    ds
        mov     cx, 40h
        mov     ds, cx
        mov     cx, [60h]               ; the cursor shape (BDA 40:60h, AH=01h)
        pop     ds
        iret
.n6:    cmp     ah, 0F6h
        jne     .x
        sti
        push    ax
        push    bx
        push    cx
        jcxz    .e
.l:     mov     al, [es:bx]
        inc     bx
        call    s_put
        loop    .l
.e:     call    s_sync
        pop     cx
        pop     bx
        pop     ax
        iret
.x:     jmp     int10x

; ---- the tick (int08, AX DX free): the screen output so far, unless 0040:00F4h is set (FMDW.SYS is receiving)
tickfl: push    es
        mov     dx, 40h
        mov     es, dx
        cmp     byte [es:0F4h], 0
        pop     es
        jne     .r
        cmp     byte [vdir], 0
        je      .v
        jmp     s_sync
.v:     cmp     byte [vcfg], 0
        je      .r
        cmp     word [vhook + 2], 0
        je      .f
        call    far [vhook]             ; a resident program draws the text VRAM itself (INT 10h AH=0F7h)
.r:     ret
.f:     jmp     v_flush

vhook:  dd      0                       ; the tick of the text VRAM goes here instead of v_flush when the segment is not 0
sok:    db      0                       ; the routine is in the sub CPU
sbusy:  db      0                       ; s_put / s_sync is running
sst:    db      0                       ; bytes to pass as they are (the parameters of 11h / 12h, the second byte of Shift-JIS)
slit:   db      0                       ; the next byte is a character (after 10h)
sdirty: db      0                       ; the routine ran: the cursor of the sub ROM follows at the next s_sync
sbn:    dw      0                       ; the bytes kept in SBUF
scur:   db      0, 0                    ; the cursor (column, row) as the routine left it
srom:   db      0                       ; the sub ROM: bit 0 its Shift-JIS text (BS), bit 1 no wrap (s_rom)
vbat:   db      0                       ; vb_run: the attribute of the sub ROM
s_c37:  db      37h, 0, 0FFh, 1         ; M, G, K = 1: the keys as they are (no expansion of the old 8-bit codes)
s_cwr:  db      0Eh, 0Dh                ; console flag bit 13 off (0Eh) / on (0Fh)
s_c02:  db      02h, 0, 07h
s_rcl:  db      03h, 3, 11h, 07h, 16h   ; PUT: the attribute 07h, a clear screen with the graphic screen
s_ib:   db      3Fh, 'YYYYYYYY', 93h, 90h, 0C3h, 90h, 07h, 0    ; TEST, JSR $90C3 (init), END, the attribute, the flags
s_crt:  db      3Fh, 'YYYYYYYY', 91h, 9Fh, 0A0h, 0AFh, 0EEh, 0, 2, 91h, 9Fh, 0A2h, 0AFh, 0EEh, 0, 2, 90h   ; TEST, MOVE +20h -> $AFEE (2), MOVE +22h -> $AFEE (2), END
        times   6 db 0
        db      0Ah, 0, 0Bh, 0          ; (+1Eh, the shared RAM +20h) R10, its value, R11, its value
