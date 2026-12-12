; FMKJ - Shift-JIS drawing of the IBM text VRAM variant (in fmvram.asm)

; ---- INT 10h AH=0F3h: loads the routine into the sub CPU and clears the graphic screen; AL=1 turns Shift-JIS on, AL=0 off
kj_ctl: push    ax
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
        mov     [kjwant], al
        mov     byte [inflush], 1
        cld
        mov     si, xthdr              ; the header of the JSR block: 3Fh, 8 pad, 93h 96 00 (JSR $9600), 90h
        mov     di, KBLK
        mov     cx, XHDRLEN
        rep movsb
        mov     byte [KBLK + 10], 96h
        mov     si, kj_eng              ; the routine: MOVE in pieces of 96 bytes to $9600
        mov     bp, 9600h
        mov     bx, kj_englen
        call    sub_load
.clr:   mov     di, krf                 ; the graphic screen is cleared: no kanji drawn
        mov     cx, 25
        xor     al, al
        rep stosb
        mov     word [kjn], 0
        mov     byte [kjon], 0
        call    kj_home                 ; clear the graphic screen, its offset 0
        mov     al, [kjwant]
        mov     [kjon], al
        mov     byte [inflush], 0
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

; AL = a byte for the operation list (KBLK + XHDRLEN + kjn)
kj_b:   push    bx
        mov     bx, [cs:kjn]
        mov     [cs:bx + KBLK + XHDRLEN], al
        inc     bx
        mov     [cs:kjn], bx
        pop     bx
        ret
; send the list when it is nearly full (an operation takes at most 6 bytes + the end byte; 112 bytes fit)
kj_room: cmp    word [cs:kjn], 104
        jb      kj_ret
kj_flush:
        cmp     word [cs:kjn], 0
        je      kj_ret
        push    ax
        push    bx
        push    cx
        push    dx
        push    si
        push    di
        push    ds
        push    es
        push    cs
        pop     ds
        push    cs
        pop     es
        mov     bx, [kjn]
        mov     byte [bx + KBLK + XHDRLEN], 0
        lea     cx, [bx + XHDRLEN + 1]  ; the header + the operations + the 00
        mov     si, KBLK
        mov     word [kjn], 0
        call    subcmd
        pop     es
        pop     ds
        pop     di
        pop     si
        pop     dx
        pop     cx
        pop     bx
        pop     ax
kj_ret: ret

kj_home: mov    ax, 25
kj_scr: mov     [cs:kjbase + 1], ah
        push    ax
        mov     al, 3
        call    kj_b
        mov     al, ah
        call    kj_b
        xor     al, al
        call    kj_b
        pop     ax
        call    kj_b
        jmp     kj_flush

; AL = byte -> CF = lead byte / trail byte
kj_lead: push   ax
        xor     al, 20h
        sub     al, 0A1h
        cmp     al, 3Ch
        pop     ax
        ret
kj_trail: cmp   al, 7Fh
        je      kj_no
        push    ax
        sub     al, 40h
        cmp     al, 0BDh
        pop     ax
        ret
kj_no:  clc
        ret

; DS:SI = a row of 80 cells, ES:DI = 80 flag bytes
kj_parse:
        mov     cx, 80
.c:     lodsw
        cmp     al, 81h
        jb      .n
        cmp     cx, 1
        je      .n
        call    kj_lead
        jnc     .n
        mov     al, [si]
        call    kj_trail
        jnc     .n
        mov     ax, 0201h
        stosw
        lodsw
        dec     cx
        loop    .c
        ret
.n:     xor     al, al
        stosb
        loop    .c
        ret

; BP = first cell of a run, CX = its length: the operations for the rows of the run
kj_rows:
        push    ax
        push    bx
        push    cx
        push    dx
        push    si
        push    di
        push    bp
        push    ds
        push    es
        push    cs
        pop     es
        mov     ax, bp
        mov     bl, 80
        div     bl
        mov     [cs:kjr0], al
        mov     ax, bp
        add     ax, cx
        dec     ax
        div     bl
        mov     [cs:kjr1], al
        mov     al, [cs:kjr0]
        mov     [cs:kjrw], al
        mov     word [cs:kjj], 0
        mov     byte [cs:kjany], 0
        cld
.row:   mov     al, [cs:kjrw]
        xor     ah, ah
        mov     bx, ax
        cmp     al, [cs:kjlast]
        jne     .new
        mov     al, [cs:krf + bx]
        or      [cs:kjany], al
        push    cs
        pop     ds
        mov     si, [kjlj]
        mov     di, [kjj]
        cmp     si, di
        je      .re
        add     si, KN
        add     di, KN
        mov     cx, 40
        rep movsw
        jmp     .re
.new:   mov     cx, 160
        mul     cx
        mov     [cs:kjoff], ax
        cmp     byte [cs:krf + bx], 0
        jne     .slow                   ; the row had kanji drawn: the full way
        mov     ax, [cs:vseg]           ; a row without a byte >= 81h now and none drawn before: no pair, nothing to parse
        mov     ds, ax
        mov     si, [cs:kjoff]
        mov     cx, 80
.sc:    lodsw
        cmp     al, 81h
        jae     .slow
        loop    .sc
        mov     di, [cs:kjj]
        add     di, KN
        xor     ax, ax
        mov     cx, 40
        rep stosw                       ; KN of the row = 0 (kj_blank reads it)
        jmp     .re
.slow:  mov     ax, [cs:kjoff]
        push    cs
        pop     ds
        mov     si, ax
        add     si, PREV
        mov     di, [kjj]
        add     di, KO
        call    kj_parse
        mov     ax, [cs:vseg]
        mov     ds, ax
        mov     si, [cs:kjoff]
        mov     di, [cs:kjj]
        add     di, KN
        call    kj_parse
        mov     si, [cs:kjoff]
        xor     bx, bx
        mov     di, [cs:kjj]
.cl:    mov     al, [cs:KN + di]
        mov     ah, [cs:KO + di]
        cmp     al, ah
        je      .st
        mov     dl, [si + 1]
        not     dl
        mov     [es:si + PREV + 1], dl
        mov     byte [cs:vfulln], 1
.st:    cmp     al, 1
        je      .new1
        or      al, al
        jnz     .nx                     ; a trail cell: its pair does it
        or      ah, ah
        jz      .nx
        mov     al, 2                   ; was kanji, is not: clear the cell
        call    kj_b
        mov     al, bl
        call    kj_b
        mov     al, [cs:kjrw]
        call    kj_b
        mov     al, 1
        call    kj_b
        call    kj_room
        jmp     short .nx
.new1:  cmp     ah, 1
        jne     .draw
        mov     ax, [si]
        cmp     ax, [es:si + PREV]
        jne     .draw
        mov     ax, [si + 2]
        cmp     ax, [es:si + PREV + 2]
        je      .nx
.draw:  mov     ah, [si]
        mov     al, [si + 2]
        call    kj_idx
        mov     dx, ax
        mov     al, 1
        call    kj_b
        mov     al, bl
        call    kj_b
        mov     al, [cs:kjrw]
        call    kj_b
        mov     al, dh
        call    kj_b
        mov     al, dl
        call    kj_b
        push    bx
        mov     bl, [si + 1]
        xor     bh, bh
        mov     al, [cs:attab + bx]
        mov     ah, al
        and     ah, 8                   ; reverse
        shl     ah, 1
        shl     ah, 1
        shl     ah, 1
        shl     ah, 1                   ; 80h
        and     al, 7
        jnz     .c
        mov     al, 7
.c:     or      al, ah
        pop     bx
        call    kj_b
        call    kj_room
.nx:    add     si, 2
        inc     di
        inc     bx
        cmp     bx, 80
        jb      .cl
        mov     di, [cs:kjj]            ; the row has kanji (the new flags KN not all 0)?
        add     di, KN
        mov     cx, 80
        xor     al, al
        repe scasb
        mov     bl, [cs:kjrw]
        mov     bh, 0
        mov     al, 0
        je      .nok
        mov     al, 1
        mov     [cs:kjany], al
.nok:   mov     [cs:krf + bx], al
.re:    mov     ax, [cs:kjj]
        mov     [cs:kjlj], ax
        add     word [cs:kjj], 80
        mov     al, [cs:kjrw]
        mov     [cs:kjlast], al
        inc     ax
        mov     [cs:kjrw], al
        cmp     al, [cs:kjr1]
        jbe     .row
        call    kj_flush
        pop     es
        pop     ds
        pop     bp
        pop     di
        pop     si
        pop     dx
        pop     cx
        pop     bx
        pop     ax
        ret

; after the text cells of a run are in VBUF (data at [vdat]): the cells of kanji pairs become blanks
kj_blank:
        cmp     byte [cs:kjany], 0
        jne     .go
        ret                             ; no pair in the run: no blanks
.go:    push    ax
        push    bx
        push    cx
        push    dx
        push    si
        mov     ax, bp
        mov     bl, 80
        div     bl                      ; AL = row, AH = column
        sub     al, [cs:kjr0]
        mov     dl, ah
        mov     bl, 80
        mul     bl
        xor     dh, dh
        add     ax, dx
        mov     si, ax                  ; the index in KN
        mov     bx, [cs:vdat]
        mov     cx, [cs:vrun]
.b:     cmp     byte [cs:si + KN], 0
        je      .n
        mov     word [cs:bx], 0020h     ; a blank, attribute 0 (the glyph incl. reverse is drawn in the graphic screen)
.n:     add     bx, 2
        inc     si
        loop    .b
        pop     si
        pop     dx
        pop     cx
        pop     bx
        pop     ax
        ret

; AH = lead byte, AL = trail byte (Shift-JIS) -> AX = the kanji ROM pattern number (notes/experiments.md E10)
kj_idx: push    bx
        push    si
        mov     bx, ax
        cmp     bh, 0A0h
        jb      .a
        sub     bh, 40h
.a:     sub     bh, 81h
        shl     bh, 1
        add     bh, 21h                 ; BH = JIS hi
        cmp     bl, 9Fh
        jb      .c
        inc     bh
        sub     bl, 7Eh                 ; BL = JIS lo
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
        or      ah, [cs:si + kj_qtab]
        pop     si
        pop     bx
        ret
kjwant: db      0
kjany:  db      0                       ; the rows of the run being drawn have a kanji pair
kjlast: db      0FFh
kjlj:   dw      0
kjbase: dw      0
krf:    times 25 db 0                   ; per row: kanji are drawn in the graphic screen
kj_qtab: db     0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 1, 0, 4, 6, 8, 0, 10, 12, 14, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
%include "src/fmkjeng.inc"
%include "src/fmxteng.inc"
