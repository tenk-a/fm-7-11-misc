; FMVRAM - IBM text VRAM (B800h) variant, mirrored to the sub CPU

; SUBMAP - the sub CPU RAM used by the shim (the free area $90C0-$9BFF, notes/experiments.md E4):
;   $90C0-$95FF  fmstr.s09 (the FM text console without a text VRAM: the FM mode)    $9600-$97C9  fmkj.s09 (the kanji of the B800 screen)
;   $96D0-$97C9  fmstr: KMAP (the FM mode; kj_ctl loads fmkj again after it)        $9800-$98FF  fmxt.s09 (the B800 transfer)
;   $9900-$9AFF  fmxt: the character and attribute tables                           $9B00-$9B0F  fmxt: workspace
;   $9B10-$9B4F  fmstr: workspace                                                   $9B50-$9B5F  fmkj: workspace
VB      equ     0B800h                  ; the IBM text VRAM segment
DOSVSEG equ     0BC00h                  ; the text VRAM of the DOS/V mode: the second half of the 32KB screen memory B800h-BFFFh (INT 10h AH=0FEh returns it)
PREV    equ     2D40h                   ; 4000 bytes in the shim segment: the screen as the sub CPU has it (IBM format)
VBUF    equ     3CE0h                   ; 128 bytes: the TEST command block (shared RAM +2...)
KBLK    equ     3D60h                   ; 126 bytes: the TEST command block of the Shift-JIS drawing (JSR $9600, the operations from +1Eh)
; KN, 160 bytes: Shift-JIS flags of two rows of the new screen (0 = single, 1 = lead cell, 2 = trail cell); KO, 160 bytes: the same for PREV
; (what the sub CPU graphic screen has).  The unified shim has them over cfgparse (run once at the init); KN is SBUF there
%ifdef UNIFIED
KN      equ     cfgparse
%else
KN      equ     2300h
%endif
KO      equ     KN + 160
MAXRUN  equ     54                     ; cells per run (the command block 13 bytes + n, hi, lo + 2 * 54 + the end 0 = 125 of 126 bytes)
XHDRLEN equ     13

; ---- init: clear the screen, forget what the sub CPU has (so that the first flush sends everything)
v_init:
%ifdef UNIFIED
        cmp     byte [cs:vcfg], 1
        jne     vi_n
        push    ax                      ; the configuration 1 (wide + DOS/V text VRAM): the VRAM is the 4000 bytes just below the shim
        mov     ax, cs
        sub     ax, 0FAh                ; (4000 bytes below the shim)
        mov     [cs:vseg], ax
        pop     ax
vi_n:
%endif
        push    ax
        push    cx
        push    di
        push    es
        call    v_clrv
        call    v_prev0
        pop     es
        pop     di
        pop     cx
        pop     ax
        ret

v_clrv: mov     es, [cs:vseg]
        xor     di, di
        mov     word [cs:vcol], di
        mov     ax, 0720h
v_fill: mov     cx, 2000
        cld
        rep stosw
        ret
v_prev0: push   cs
        pop     es
        mov     di, PREV
        xor     ax, ax
        jmp     v_fill

; ---- the cursor into the BIOS data area (0040:0050 = column, row of page 0)
v_setcur:
        push    ax
        push    es
        mov     ax, 40h
        mov     es, ax
        mov     ax, [cs:vcol]
        mov     [es:50h], ax
        pop     es
        pop     ax
        ret

; ---- DI = offset of the cell (row AL, column AH) ... AL = row, AH = column -> DI
v_cell: push    ax
        push    bx
        mov     bl, ah                  ; column
        mul     byte [cs:vcols]         ; AX = row * the number of columns
        xor     bh, bh
        add     ax, bx
        shl     ax, 1
        mov     di, ax
        pop     bx
        pop     ax
        ret

; ---- scroll the whole screen up by one line (the teletype at the bottom)
v_scrollup:
        push    ax
        push    bx
        push    cx
        mov     ax, 24 << 8
        mov     bx, 0601h
        mov     ch, [cs:vcols]
        xor     cl, cl
        call    v_hint
        cmp     byte [cs:vrlo], 0
        je      .t0
        dec     byte [cs:vrlo]
.t0:    pop     cx
        pop     bx
        push    cx
        push    si
        push    di
        push    ds
        push    es
        mov     ax, [cs:vseg]
        mov     ds, ax
        mov     es, ax
        mov     al, [cs:vcols]
        xor     ah, ah
        mov     si, ax
        shl     si, 1                   ; the second row
        mov     di, ax                  ; (the columns, kept)
        mov     cl, 24
        mul     cl                      ; AX = the cells of 24 rows
        mov     cx, ax
        push    di
        xor     di, di
        cld
        rep movsw                       ; DI = the start of the last row now
        pop     cx                      ; the columns
        mov     ax, 0720h
        rep stosw
        pop     es
        pop     ds
        pop     di
        pop     si
        pop     cx
        pop     ax
        ret

; ---- line feed of the teletype
v_lf:   inc     byte [cs:vrow]
        cmp     byte [cs:vrow], 25
        jb      .r
        mov     byte [cs:vrow], 24
        call    v_scrollup
.r:     ret

v_rowm: mov     al, [vrow]
        cmp     al, [vrlo]
        jae     .h
        mov     [vrlo], al
.h:     cmp     al, [vrhi]
        jbe     .r
        mov     [vrhi], al
.r:     ret

; ---- teletype: AL = character (BEL ignored, BS, LF, CR, anything else is stored with the attribute of the cell)
v_tty:  mov     byte [cs:vtty], 1
        push    ax
        push    bx
        push    di
        push    es
        cmp     al, 0Dh
        ja      .nc
        cmp     al, 7
        je      .o
        cmp     al, 8
        jne     .n8
        cmp     byte [cs:vcol], 0
        je      .o
        dec     byte [cs:vcol]
        jmp     short .o
.n8:    cmp     al, 0Dh
        jne     .nd
        mov     byte [cs:vcol], 0
        jmp     short .o
.nd:    cmp     al, 0Ah
        jne     .nc
        call    v_lf
        jmp     short .o
.nc:    mov     bl, al
        mov     ax, [cs:vcol]
        xchg    al, ah
        call    v_cell
        mov     es, [cs:vseg]
        mov     [es:di], bl
        inc     byte [cs:vcol]
        mov     ah, [cs:vcols]
        cmp     byte [cs:vcol], ah
        jb      .o
        mov     byte [cs:vcol], 0
        call    v_lf
.o:     call    v_setcur
        pop     es
        pop     di
        pop     bx
        pop     ax
        ret

v_act:  mov     byte [cs:vidle], 0      ; screen activity: compare on every tick again
        mov     byte [cs:vwait], 1
        ret

v_clamp: cmp    dh, 24
        jbe     .r
        mov     dh, 24
.r:     mov     al, [cs:vcols]
        dec     ax
        cmp     dl, al
        jbe     .c
        mov     dl, al
.c:     ret

v_left: mov     ax, [cs:vcells]
        shl     ax, 1
        sub     ax, di
        shr     ax, 1
        cmp     cx, ax
        jbe     .r
        mov     cx, ax
.r:     ret

; ---- INT 10h
int10:
%ifdef UNIFIED
        jmp     near [cs:x10]           ; the rest of the shim (src/fmcon.asm s_pre10: the FM mode, AH=01h) when it is loaded, else int10_c
int10_c:
%endif
        cmp     ah, 0Eh
        jne     .nt
        cli
        call    v_act
        call    v_tty
        iret
.nt:
%ifdef VMEASURE
        cmp     ah, 0F1h
        jne     .nm1
        mov     ax, [cs:vm_n]
        mov     bx, [cs:vm_last]
        mov     cx, [cs:vm_cells]
        mov     dx, [cs:vm_sum]
        iret
.nm1:   cmp     ah, 0F2h
        jne     .nm2
        mov     word [cs:vm_sum], 0
        iret
.nm2:
%endif
        cmp     ah, 0F3h
        jne     .nf3
%ifdef UNIFIED
        call    m_set
%else
        call    v_mode
%endif
        iret
.nf3:   cmp     ah, 0F4h                ; AH=0F4h: AL = the text mode now
        jne     .nf4
        mov     al, [cs:vmode]
        iret
.nf4:   cmp     ah, 0F5h                ; AH=0F5h: AL = the configuration (0 wide, 1 wide + DOS/V VRAM, 2 XT)
        jne     .nf5
%ifdef UNIFIED
        mov     al, [cs:vcfg]
%else
        mov     al, 2
%endif
        iret
.nf5:   cmp     ah, 3
        je      .nfull
        cmp     ah, 8
        je      .nfull
        cmp     ah, 0Fh
        je      .nfull
        call    v_act
        cmp     ah, 0FEh                ; DOS/V: AH=0FEh the address of the text VRAM: ES = its segment (B800h; DOSVSEG in the DOS/V mode), DI as given
        jne     .nfe
        push    ax
        mov     ax, [cs:vseg]
        mov     es, ax
        pop     ax
        iret
.nfe:   cmp     ah, 0FFh                ; DOS/V: AH=0FFh the cells ES:DI, CX cells were changed
        jne     .nff
        call    v_ffupd
        iret
.nff:   cmp     ax, 1130h               ; AX=1130h font information: 16 rasters, 25 rows (ES:BP is not set)
        jne     .n30
        mov     cx, 16
        mov     dl, 24
        iret
.n30:   cmp     ah, 2                   ; what writes into the VRAM: everything but the cursor and the read functions
        je      .nfull
        mov     byte [cs:vfulln], 1
.nfull: cmp     ah, 0Fh
        jne     .n0f
        mov     al, [cs:vmno]           ; AL = mode (3 = 80x25, 1 = 40x25 colour), AH = the columns
        mov     ah, [cs:vcols]
        xor     bh, bh
        iret
.n0f:   cmp     ah, 03h
        jne     .n03
        mov     dh, [cs:vrow]
        mov     dl, [cs:vcol]
        mov     cx, 000Fh               ; (with src/fmcon.asm loaded, s_pre10 answers: the shape of AH=01h)
        xor     ax, ax
        iret
.n03:   cmp     ah, 08h
        jne     .n08
        push    es
        push    di
        mov     al, [cs:vrow]
        mov     ah, [cs:vcol]
        call    v_cell
        mov     ax, [cs:vseg]
        mov     es, ax
        mov     ax, [es:di]
        pop     di
        pop     es
        iret
.n08:   cmp     ah, 0F0h
        jne     .nf0
%ifdef CON_SUB
        jmp     rawput
%else
        iret
%endif
.nf0:   push    ax
        push    bx
        push    cx
        push    dx
        push    si
        push    di
        push    ds
        push    es
        push    cs
        pop     ds
        cld
        cmp     ah, 0
        je      .mode
        cmp     ah, 2
        je      .setpos
        cmp     ah, 6
        je      .scroll
        cmp     ah, 7
        je      .scroll
        cmp     ah, 9
        je      .wrch
        cmp     ah, 0Ah
        je      .wrch
        cmp     ah, 13h
        je      .wrstr
        jmp     .done                   ; 01 cursor type, 05 page, 0Bh palette ...: nothing to do
.mode:  and     al, 7Fh                 ; AL = 0, 1: 40x25 (single byte modes only), the others: 80x25
        mov     bl, 80
        cmp     al, 0
        je      .m40
        cmp     al, 1
        jne     .m80
.m40:   cmp     byte [cs:kjon], 0
        jne     .m80
        mov     bl, 40
.m80:   mov     al, bl
        call    v_setcols
        call    v_clrv                  ; set mode: clear the screen, cursor home
        jmp     .cur
.setpos: call   v_clamp
        call    v_rowm
        mov     [vrow], dh
        mov     [vcol], dl
        call    v_rowm
        jmp     .cur
.wrch:  mov     bh, al                  ; AH=09/0A: AL = character, BL = attribute (09 only), CX = count; the cursor stays
        mov     dl, ah
        mov     ax, [vcol]
        xchg    al, ah
        call    v_cell
        mov     es, [vseg]
        call    v_left
        jcxz    .wlz
        mov     ax, bx
        xchg    al, ah
        cmp     dl, 9
        jne     .wl3
        rep stosw
        jmp     short .wlz
.wl3:   stosb
        inc     di
        loop    .wl3
.wlz:   jmp     .done
.wrstr: ; AH=13h: AL = mode (bit 0: cursor moves, bit 1: attributes in the string), BL = attribute, ES:BP = string, CX = length, DH,DL = position
        mov     [vfn], al
        call    v_clamp
        mov     si, bp
        push    es
        pop     ds                      ; DS:SI = the string
        mov     ax, [cs:vseg]
        mov     es, ax
        mov     al, dh
        mov     ah, dl
        call    v_cell                  ; DI = the cell
        call    v_left
        jcxz    .wse
        test    byte [cs:vfn], 2
        jnz     .wsa
        mov     ah, bl
.ws:    lodsb
        stosw
        loop    .ws
        jmp     short .wse
.wsa:   rep movsw
.wse:   push    cs
        pop     ds
        test    byte [vfn], 1
        jz      .done
        mov     ax, di
        shr     ax, 1
        div     byte [vcols]            ; AL = row, AH = column
        mov     dx, ax
        xchg    dh, dl
        jmp     .setpos
.scroll: ; AH=06/07: AL = lines (0 = all), BH = fill attribute, CH,CL = top-left row,column; DH,DL = bottom-right
        mov     [vfn], ah
        mov     [vn], al
        mov     [vatr], bh
        call    v_clamp
        mov     [vt], ch
        mov     [vl], cl
        mov     [vb], dh
        cmp     ch, dh
        ja      .done
        cmp     cl, dl
        ja      .done
        mov     al, dh
        sub     al, ch
        inc     al                      ; the height of the window
        mov     ah, dl
        sub     ah, cl
        inc     ah
        mov     [vw], ah                ; the width
        mov     bl, [vn]
        or      bl, bl
        jz      .sall
        cmp     bl, al
        jb      .sn
.sall:  mov     bl, al                  ; clear the window: scroll by the whole height
.sn:    mov     [vn], bl
        cmp     bl, al
        jae     .nh
        mov     ax, [vt]
        mov     cx, [vl]
        mov     bh, [vfn]
        call    v_hint
.nh:    mov     ax, [vseg]
        mov     es, ax
        mov     ds, ax
        mov     si, vt
        call    v_wset
        call    v_wmove
        mov     dl, [cs:vn]             ; BL = first row to fill (on by the step), DL = row count; the rows left behind
        mov     al, bl
        mov     bh, [cs:vatr]
.fl:    call    v_cell
        push    ax
        mov     ah, bh
        mov     al, 20h
        mov     cl, [cs:vw]
        rep stosw
        pop     ax
        add     al, dh
        dec     dl
        jnz     .fl
        jmp     short .done
.cur:   call    v_setcur
.done:  pop     es
        pop     ds
        pop     di
        pop     si
        pop     dx
        pop     cx
        pop     bx
        pop     ax
        iret


; ---- flush: send the cells that differ from PREV to the sub CPU
v_flush:
        cmp     byte [cs:subbusy], 0
        jne     .r
%ifdef UNIFIED
        cmp     byte [cs:vdir], 0
        jne     .r                      ; the FM mode: the text VRAM is not shown
%endif
        cmp     byte [cs:inflush], 0
        jne     .r
        dec     byte [cs:vwait]         ; idle back-off: 1, 2, 3 or 4 ticks between the compares
        jnz     .r
        mov     byte [cs:vsent], 0
        mov     byte [cs:inflush], 1
%ifdef VMEASURE
%ifndef XT_SUBTIME
        call    vm_start
%endif
%endif
        push    ax
        push    bx
        push    cx
        push    dx
        push    si
        push    di
        push    bp
        push    ds
        push    es
        sti
        cld
        cmp     byte [cs:xtok], 0
        jne     .xok
        call    xt_load                 ; the sub CPU routine and the translation tables (again after a mode change)
        jc      .bk                     ; no answer: at the next tick
.xok:   mov     byte [cs:kjlast], 0FFh
        call    v_applyhint
        ; the range to compare: all 2000 cells, when nothing told what was written (programs that write the VRAM themselves) or the screen was
        ; written by INT 10h other than the teletype (vfulln).  Else only the cells of INT 10h AH=0FFh (DOS/V) and the rows of the teletype - and
        ; all again every 4th flush (every 8th with AH=0FFh in use; never in the DOS/V mode: the program reports every change)
        push    cs
        pop     ds
        call    v_rowm
        xor     ax, ax
        xchg    al, [vtty]
        test    byte [vmode], 4
        jnz     .dosv
        cmp     [vfulln], ah
        jne     .fulln
        cmp     [vffseen], ah
        jne     .cnt
        or      al, al
        jz      .fulln
.cnt:   dec     byte [vfullc]
        jnz     .rng
.fulln: mov     ah, 4
        add     ah, [vffseen]
        mov     [vfullc], ah
.full:  mov     byte [vfulln], 0
        xor     bx, bx
        mov     dx, [vcells]
        jmp     short .rn
.dosv:  cmp     [vfulln], ah            ; (the other BIOS writes and the mode changes still compare everything once)
        jne     .full
.rng:   mov     bx, [vdlo]
        mov     dx, [vdhi]
        or      al, al
        jz      .rn
        mov     al, [vcols]
        mul     byte [vrlo]
        cmp     ax, bx
        jae     .rh
        mov     bx, ax
.rh:    mov     al, [vrhi]
        inc     ax
        mul     byte [vcols]
        cmp     ax, dx
        jbe     .rn
        mov     dx, ax
.rn:    mov     [vend], dx              ; (nothing reported: the begin BX is above the end)
        mov     word [vdlo], 2000
        mov     word [vdhi], 0
        mov     al, [vrow]
        mov     ah, al
        mov     [vrlo], ax
        mov     bp, bx                  ; BP = the cell index
.scan:  cmp     bp, [cs:vend]
        jae     .cursor
        mov     ax, [cs:vseg]
        mov     ds, ax
        push    cs
        pop     es
        mov     si, bp
        shl     si, 1
        mov     di, si
        add     di, PREV
        mov     cx, [cs:vend]
        sub     cx, bp
        repe cmpsw
        je      .cursor                 ; no difference left
        ; the first difference is one cell before SI/DI
        mov     bp, [cs:vend]
        sub     bp, cx
        dec     bp                      ; BP = its index
        mov     cx, [cs:vend]
        sub     cx, bp
        cmp     cx, MAXRUN
        jbe     .n
        mov     cx, MAXRUN
.n:     ; trim unchanged cells from the end of the run
        mov     si, bp
        add     si, cx
        dec     si
        shl     si, 1                   ; DS:SI = the last cell of the run
        mov     di, si
        add     di, PREV
.tr:    cmp     cx, 1
        jbe     .send
        mov     ax, [si]
        cmp     ax, [es:di]
        jne     .send
        dec     cx
        dec     si
        dec     si
        dec     di
        dec     di
        jmp     .tr
.send:  mov     byte [cs:vsent], 1
%ifdef UNIFIED
        test    byte [cs:srom], 1
        jz      .ex
        call    vb_run                  ; Shift-JIS by the sub ROM (BS): PUT (BP -> the next cell)
        jmp     .scan
.ex:
%endif
        cmp     byte [cs:kjon], 0
        je      .nk
        call    kj_rows                 ; Shift-JIS pairs: the drawing operations for the rows of the run
.nk:
%ifdef VMEASURE
        add     [cs:vm_cells], cx
%endif
        ; build the command block at VBUF: 3Fh, 8 padding, JSR $9800, END (xthdr), then the run for the sub CPU routine (fmxt.s09): n, hi, lo, the n cells as they
        ; are in the IBM VRAM (the sub CPU translates them), 0 = the end.  PREV gets the cells on the way.
        mov     [cs:vrun], cx
        xor     dx, dx
        cmp     cx, 3
        jb      .nf
        cmp     byte [cs:kjon], 0
        je      .eq
        cmp     byte [cs:kjany], 0
        jne     .nf
.eq:    mov     si, bp
        shl     si, 1
        lea     di, [si + 2]
        push    cx
        dec     cx
        push    es
        push    ds
        pop     es
        repe cmpsw
        pop     es
        pop     cx
        jne     .nf
        mov     dl, 0FEh
.nf:    push    ds
        push    cs
        pop     ds
        mov     di, VBUF
        mov     si, xthdr
        push    cx
        mov     cx, XHDRLEN
        rep movsb
        pop     cx
        pop     ds                      ; DS = the text VRAM again
        or      dl, dl
        jz      .nf2
        mov     al, dl
        stosb
.nf2:   mov     al, cl
        stosb                           ; n
        mov     ax, bp
        shl     ax, 1
        add     ax, 8000h
        xchg    al, ah
        stosw                           ; hi, lo
        mov     [cs:vdat], di           ; the cells start here (kj_blank)
        mov     si, bp
        shl     si, 1                   ; DS:SI = the first cell
        mov     bx, si
        add     bx, PREV                ; BX = its PREV slot
        push    cx
        push    si
        or      dl, dl
        jz      .nf3
        mov     cx, 1
.nf3:   rep movsw                       ; the cells into the block
        mov     dx, di
        pop     si
        pop     cx
        mov     di, bx
        rep movsw                       ; PREV := the cells
        mov     di, dx
        xor     al, al
        stosb                           ; the end of the list
        cmp     byte [cs:kjon], 0
        je      .nb
        call    kj_blank                ; the cells of a pair are blank in the text layer
.nb:    mov     cx, di
        sub     cx, VBUF                ; the length of the block
        push    cs
        pop     ds
        mov     si, VBUF
%ifdef XT_SUBTIME
%ifdef XT_IDLEFIRST
        xor     ah, ah
        call    subwait                 ; (measurement: the sub CPU done with the run before, so the time is the send alone)
%endif
        call    vm_start                ; (measurement: the times of the sends alone)
%endif
        call    subcmd
%ifdef XT_SUBTIME
        call    vm_end
%endif
        add     bp, [cs:vrun]
        jmp     .scan
.cursor: push   cs
        pop     ds
        mov     al, [vcol]
        mov     ah, [vrow]
        cmp     al, [vsentc]
        jne     .sc
        cmp     ah, [vsentr]
        je      .fin
.sc:    mov     byte [vsent], 1
        mov     [vsentc], al
        mov     [vsentr], ah
        cmp     byte [vcols], 80
        je      .sba80
        mov     dl, al                  ; 40 columns: the sub ROM counts 80 cells per row: the cell index row * 40 + col -> (index mod 80, index div 80)
        mov     al, ah
        mov     bl, [vcols]
        mul     bl
        xor     dh, dh
        add     ax, dx
        mov     bl, 80
        div     bl
        mov     [vsba + 1], ah
        mov     [vsba + 2], al
        jmp     short .sbago
.sba80: mov     [vsba + 1], al
        mov     [vsba + 2], ah
.sbago:
        mov     bx, vsba
        mov     cx, 3
        push    cs
        pop     es
        mov     ah, 0F0h
        call    rawput_near
.fin:   cmp     byte [cs:vsent], 0
        jne     .act
        cmp     byte [cs:vidle], 3
        jae     .bk
        inc     byte [cs:vidle]
        jmp     short .bk
.act:   mov     byte [cs:vidle], 0
.bk:
%ifdef VMEASURE
%ifndef XT_SUBTIME
        call    vm_end
%endif
%endif
        mov     al, [cs:vidle]
        inc     al
        mov     [cs:vwait], al
        pop     es
        pop     ds
        pop     bp
        pop     di
        pop     si
        pop     dx
        pop     cx
        pop     bx
        pop     ax
        mov     byte [cs:inflush], 0
.r:     ret

; ---- the sub CPU routine of the text transfer (fmxt.s09, JSR $9800) and its two translation tables: $9900 IBM character -> FM character (chtabp),
; $9A00 IBM attribute -> FM attribute (attab).  CF = no answer (xtok stays 0: the next flush tries again)
xt_load:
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
        pop     ds
        push    cs
        pop     es
        mov     si, xt_eng
        mov     bp, 9800h
        mov     bx, xt_englen
        call    sub_load
        jc      .r
        mov     si, [chtabp]
        mov     bp, 9900h
        mov     bx, 256
        call    sub_load
        jc      .r
        mov     si, attab
        mov     bp, 9A00h
        mov     bx, 256
        call    sub_load
        jc      .r
        mov     byte [xtok], 1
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

; MOVE BX bytes from DS:SI to the sub CPU address BP, in pieces of 96 bytes (DS = ES = CS); CF = no answer
sub_load:
.mv:    mov     dx, bx
        cmp     dx, 96
        jbe     .l
        mov     dx, 96
.l:     mov     di, VBUF
        mov     al, 3Fh
        stosb
        mov     cx, 8
        mov     al, 'Y'
        rep stosb
        mov     al, 91h
        stosb
        mov     al, 9Fh
        stosb
        mov     al, 0A0h
        stosb
        mov     ax, bp
        xchg    al, ah
        stosb
        xchg    al, ah
        stosb
        xor     al, al
        stosb
        mov     al, dl
        stosb
        mov     al, 90h
        stosb
        mov     cx, VBUF + 1Eh
        sub     cx, di
        xor     al, al
        rep stosb
        mov     cx, dx
        rep movsb
        mov     cx, di
        sub     cx, VBUF
        push    si
        push    bx
        push    dx
        mov     si, VBUF
        call    subcmd
        pop     dx
        pop     bx
        pop     si
        jc      .r
        add     bp, dx
        sub     bx, dx
        jnz     .mv
.r:     ret

xthdr:  db      3Fh, 'Y', 'Y', 'Y', 'Y', 'Y', 'Y', 'Y', 'Y', 93h, 98h, 00h, 90h    ; XHDRLEN bytes: TEST, 8 padding, JSR $9800, END
xtok:   db      0                       ; the sub CPU has the routine and the tables

%ifdef VMEASURE
; measurement build: the time of every flush in PTM counts (9.7 kHz: 103 us; 533 counts = one clock tick), read with INT 10h AH=0F1h:
; AX = number of flushes, BX = time of the last one, CX = cells the last one sent, DX = sum of the times; AH=0F2h clears the sum.
vm_cnt: ; AX = the PTM counter now
        push    dx
        mov     dx, 0FD3Ch
        in      al, dx
        mov     ah, al
        inc     dx
        in      al, dx                  ; AX = MSB, LSB
        pop     dx
        ret
vm_start:
        push    ax
        mov     word [cs:vm_cells], 0
        call    vm_cnt
        mov     [cs:vm_c0], ax
        mov     ax, [cs:ticklo]
        mov     [cs:vm_t0], ax
        pop     ax
        ret
vm_end: push    ax
        push    bx
        call    vm_cnt
        mov     bx, [cs:vm_c0]
        sub     bx, ax                  ; counts within the tick (the timer counts down)
        push    dx
        mov     ax, [cs:ticklo]
        sub     ax, [cs:vm_t0]
        mov     dx, 533
        mul     dx
        add     ax, bx
        pop     dx
        mov     [cs:vm_last], ax
        add     [cs:vm_sum], ax
        inc     word [cs:vm_n]
        pop     bx
        pop     ax
        ret
vm_n:     dw 0
vm_last:  dw 0
vm_sum:   dw 0
vm_cells: dw 0
vm_c0:    dw 0
vm_t0:    dw 0
%endif
; ---- translation tables (XLAT): IBM attribute -> FM-11 attribute, IBM character -> FM-11 font character
%define GR(c) (((c) & 1) | (((c) & 2) << 1) | (((c) & 4) >> 1))     ; IBM colour B=1 G=2 R=4 -> FM-11 B=1 R=2 G=4
attab:
%assign a 0
%rep 256
%assign bg ((a >> 4) & 7)
%assign fg (a & 7)
%if bg == 0
%assign r (GR(fg) | ((a & 8) << 2))
%else
%assign r (GR(bg) | 8)                ; a background: the reverse of its colour (one colour per cell in the FM text: a block of the background colour, the glyph black)
%endif
        db      r
%assign a a + 1
%endrep
; the character tables: chtab1 = CP437 -> the FM font (fmcp437.inc, static); the others are built in CHTABW (v_mode): the FM font codes as they are (00h is a blank),
; or for Shift-JIS + CP437 (AX): the codes 00h-1Fh of chtab1, the rest as they are (the half-width kana A1h-DFh stay kana)
CHTABW  equ     3F00h                   ; 256 bytes in the shim segment (above the stack)
%include "src/fmcp437.inc"

; ---- scroll hints: a scroll of full-width rows t..b by n lines (INT 10h AH=06h, the teletype at the bottom) is remembered; the next flush
; shifts PREV and the sub CPU text VRAM (one MOVE inside the sub CPU) the same way, so that the compare finds only the new lines.
; A hint never makes the screen wrong: PREV and the sub CPU are shifted together and the compare then fixes every remaining difference.
; AL = top row, AH = bottom row, CL = left column, CH = columns, BL = lines, BH = 6 up / 7 down
v_hint:
%ifdef UNIFIED
        cmp     byte [cs:srom], 3       ; BS: only the whole screen (the sub ROM scrolls); EX: the rows with kanji are drawn again (vb_scr)
        jne     .k
        cmp     ax, 24 << 8
        jne     .no
        cmp     cx, 80 << 8
        jne     .no
        cmp     bh, 6
        jne     .no
.k:
%else
        cmp     byte [cs:kjon], 0
        jne     .no                     ; no hints with Shift-JIS: the graphic screen would not scroll with the text
%endif
        cmp     byte [cs:vh_on], 0
        je      .new
        cmp     byte [cs:vh_on], 1
        jne     .no                     ; already given up for this round
        cmp     ax, [cs:vh_t]
        jne     .bad
        cmp     cx, [cs:vh_l]
        jne     .bad
        cmp     bh, [cs:vh_d]
        jne     .bad
        add     [cs:vh_n], bl
        jnc     .r
.bad:   mov     byte [cs:vh_on], 2
.no:    mov     byte [cs:vfulln], 1
.r:     ret
.new:   mov     [cs:vh_t], ax
        mov     [cs:vh_l], cx
        mov     [cs:vh_n], bx
        mov     byte [cs:vh_on], 1
        ret

v_wset:mov     bx, [cs:si + 2]
        mov     ah, bl
        mov     dh, 1
        mov     dl, [cs:si + 4]
        mov     bl, [cs:si]
        cmp     byte [cs:si + 5], 7
        jne     .u
        mov     bl, [cs:si + 1]
        neg     dl
        neg     dh
.u:     mov     al, [cs:si + 1]
        sub     al, [cs:si]
        inc     ax
        sub     al, [cs:si + 4]
        ret

v_wmove:
        xor     cx, cx
.su:    or      al, al
        jz      .r
        push    ax
        mov     al, bl
        call    v_cell
        mov     si, di
        add     al, dl
        call    v_cell
        xchg    si, di
        mov     cl, bh
        rep movsw
        pop     ax
        add     bl, dh
        dec     ax
        jmp     .su
.r:     ret

; at the start of a flush: apply the hint to PREV and to the sub CPU
v_applyhint:
        cmp     byte [cs:vh_on], 1
        mov     byte [cs:vh_on], 0
        je      .go
        ret
.go:    push    ax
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
        cld
        mov     si, vh_t
        call    v_wset
        ja      .mv
        mov     byte [vfulln], 1        ; scrolled out completely: nothing to move
        jmp     .done
.mv:    push    ax
        mov     si, xthdr               ; the block of the sub CPU routine (xthdr): FF src dst bytes rows step (the rows copied inside the sub CPU), 0
        mov     di, VBUF
        mov     cx, XHDRLEN
        rep movsb
        mov     byte [di], 0FFh
        lea     si, [di + 1]
        mov     ch, al
        mov     al, bl
        add     al, dl
        call    .ad
        mov     al, bl
        call    .ad
        mov     al, bh
        shl     al, 1
        mov     ah, ch
        mov     [si], ax
        mov     al, [vcols]
        shl     al, 1
        xor     ah, ah
        or      dh, dh
        jns     .p
        neg     ax
.p:     xchg    al, ah
        mov     [si + 2], ax
        mov     byte [si + 4], 0
        pop     ax
        push    ax
        push    bx
        mov     cx, cs
        add     cx, PREV >> 4
        mov     ds, cx
        mov     es, cx
        call    v_wmove                 ; PREV: the same shift
        push    cs
        pop     ds
        push    cs
        pop     es
        pop     bx
        pop     ax
%ifdef UNIFIED
        call    vb_scr                  ; BS: the sub ROM scrolls (not back here)
%endif
        mov     si, VBUF
        mov     cx, XHDRLEN + 10
        call    subcmd
.done:  pop     es
        pop     ds
        pop     di
        pop     si
        pop     dx
        pop     cx
        pop     bx
        pop     ax
        ret
.ad:    push    ax
        call    v_cell
        xchg    ax, di
        add     ah, 80h
        xchg    al, ah
        mov     [si], ax
        inc     si
        inc     si
        pop     ax
        ret
vh_on:  db      0
vh_t:   db      0
vh_b:   db      0
vh_l:   db      0
vh_w:   db      0
vh_n:   db      0
vh_d:   db      0
vwait:  db      1
vidle:  db      0
vsent:  db      0
vsba:   db      12h, 0, 0
vr1:    db      1, 0
vsentc: db      0FFh
vsentr: db      0FFh
inflush: db     0
vcol:   db      0
vrow:   db      0
vchr:   db      0
vatr:   db      0
vt:     db      0
vb:     db      0
vl:     db      0
vw:     db      0
vn:     db      0
vfn:    db      0
vrun:   dw      0
vdat:   dw      0
vcols:  db      80                      ; the columns of the text screen: 80, or 40 (INT 10h AH=0, AL=0/1: single byte modes only)
vmno:   db      3                       ; the BIOS mode number: 3 (80x25) or 1 (40x25)
vcells: dw      2000                    ; the cells of the text screen: 80x25 or 40x25
vseg:   dw      VB                      ; the segment of the text VRAM now (B800h, or DOSVSEG in the DOS/V modes)
vdlo:   dw      2000                    ; INT 10h AH=0FFh: the range of cells reported since the last flush
vdhi:   dw      0
vend:   dw      2000
vffseen: db     0
vfulln: db      1
vfullc: db      4
vtty:   db      0
vrlo:   db      0
vrhi:   db      0
vmode:  db      1
chtabp: dw      chtab1
kjon:   db      0
kjn:    dw      0
kjr0:   db      0
kjr1:   db      0
kjrw:   db      0
kjj:    dw      0
kjoff:  dw      0


; ---- the text mode (INT 10h AH=0F3h): AL bit 2 = the DOS/V mode (text VRAM at DOSVSEG), bit 0 = CP437 -> FM font conversion of the single bytes, bit 1 = Shift-JIS pairs (AX style):
; 0 FM font codes, 1 CP437, 2 FM font codes + Shift-JIS, 3 CP437 + Shift-JIS.  Then everything is sent again
v_mode: mov     byte [cs:vfulln], 1
        push    ax
        push    bx
        push    cx
        push    di
        push    es
        call    v_chtab
        mov     [cs:vmode], ah
        mov     byte [cs:xtok], 0       ; the character table of the sub CPU changes
%ifdef UNIFIED
        cmp     byte [cs:vcfg], 2
        jne     .nosw0                  ; (the configuration 1 has its VRAM below the shim already: bit 2 changes nothing)
%endif
        push    si
        push    ds
        mov     bx, VB
        test    ah, 4                   ; bit 2: the DOS/V mode: the text VRAM moves to DOSVSEG (the programs get it from INT 10h AH=0FEh)
        jz      .sg
        mov     bx, DOSVSEG
.sg:    mov     cx, [cs:vseg]
        cmp     bx, cx
        je      .nosw
        mov     ds, cx
        mov     es, bx
        xor     si, si
        xor     di, di
        mov     cx, 2000
        cld
        rep movsw                       ; the screen goes along
        mov     [cs:vseg], bx
.nosw:  pop     ds
        pop     si
.nosw0:
        xor     al, al
        test    ah, 2                   ; bit 1: Shift-JIS pairs
        jz      .k80
        mov     al, 80                  ; Shift-JIS: 80 columns (the pairs of cells)
        call    v_setcols
        mov     al, 1
.k80:   cmp     al, [cs:kjon]
        je      .z
        call    kj_ctl                  ; Shift-JIS on (loads the routine) / off (clears the graphic screen)
.z:     call    v_prev0                 ; PREV = 0: the next flush sends the whole screen
        mov     byte [cs:vwait], 1
        pop     es
        pop     di
        pop     cx
        pop     bx
        pop     ax
        ret

; AL = the text mode -> chtabp (the character table of the mode: chtab1, or built in CHTABW), AH = the mode; BX changed
v_chtab:
        mov     ah, al
        mov     bx, chtab1
        test    ah, 1                   ; bit 0: CP437 -> FM font
        jz      .id
        mov     al, ah
        and     al, 3
        cmp     al, 3                   ; with Shift-JIS (AX): the half-width kana A1h-DFh stay kana
        je      .id
        jmp     short .t
.id:    push    cx                      ; CHTABW: the codes as they are ...
        push    di
        push    es
        push    cs
        pop     es
        mov     di, CHTABW
        mov     cx, 256
        xor     al, al
.idl:   stosb
        inc     al
        loop    .idl
        test    ah, 1
        jnz    .ax
        mov     byte [cs:CHTABW], 20h   ; ... 00h is a blank (the FM font mode)
        jmp     short .idx
.ax:    push    ds                      ; ... and 00h-1Fh from CP437 (AX)
        push    si
        push    cs
        pop     ds
        mov     si, chtab1
        mov     di, CHTABW
        mov     cx, 32
        rep movsb
        pop     si
        pop     ds
        mov     di, CHTABW + 8          ; the AX codes of the line drawing (AX.DEF of VZ): 08h - 09h | 0Ah ,- 0Bh -. 0Ch -' 0Dh |_
        mov     al, 95h
        stosb
        mov     al, 96h
        stosb
        mov     al, 98h
        stosb
        mov     al, 99h
        stosb
        mov     al, 9Bh
        stosb
        mov     al, 9Ah
        stosb
.idx:   pop     es
        pop     di
        pop     cx
        mov     bx, CHTABW
.t:     mov     [cs:chtabp], bx
        ret

; ---- INT 10h AH=0FFh (DOS/V): ES:DI = the first cell, CX = the number of cells.  Only programs of the text VRAM B800h are taken; the range is remembered
; (union) and the next flush compares only that.
v_ffupd:
        push    ax
        push    dx
        mov     ax, es
        cmp     ax, [cs:vseg]
        jne     .r
        mov     byte [cs:vffseen], 4
        mov     ax, di
        shr     ax, 1                   ; the first cell
        cmp     ax, [cs:vcells]
        jae     .r
        mov     dx, ax
        add     dx, cx                  ; the end
        cmp     dx, [cs:vcells]
        jbe     .e
        mov     dx, [cs:vcells]
.e:     cmp     ax, [cs:vdlo]
        jae     .h
        mov     [cs:vdlo], ax
.h:     cmp     dx, [cs:vdhi]
        jbe     .r
        mov     [cs:vdhi], dx
.r:     pop     dx
        pop     ax
        ret


; ---- the number of columns: AL = 40 or 80.  The sub CPU CRTC (R1 = the columns / 2: $AFEE = the register, $AFEF = the data) is written with a MOVE of 2 bytes,
; the BDA (mode, columns, page size) follows; the screen is cleared and everything is sent again (the sub CPU clears its text VRAM when R1 changes).
v_setcols:
        cmp     al, [cs:vcols]
        je      .r0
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
        mov     byte [inflush], 1
        mov     [vcols], al
        xor     ah, ah
        mov     cl, 25
        mul     cl
        mov     [vcells], ax            ; the cells of the screen
        mov     byte [vmno], 3
        cmp     byte [vcols], 80
        je      .m
        mov     byte [vmno], 1
.m:     cld
        mov     al, [vcols]             ; MOVE (sub_load) 2 bytes -> $AFEE: 01, R1
        shr     al, 1
        mov     [vr1 + 1], al
        mov     si, vr1
        push    bp
        mov     bp, 0AFEEh
        mov     bx, 2
        call    sub_load
        pop     bp
        xor     ax, ax                 ; the BDA: mode, columns, page size
        mov     es, ax
        mov     al, [vmno]
        mov     [es:449h], al
        mov     al, [vcols]
        xor     ah, ah
        mov     [es:44Ah], ax
        mov     cl, 25
        mul     cl
        shl     ax, 1
        mov     [es:44Ch], ax
        call    v_clrv                  ; the screen is cleared, the sub CPU has nothing: PREV = 0
        call    v_prev0
        mov     word [vsentc], 0FFFFh   ; the cursor again
        mov     byte [vfulln], 1
        mov     byte [inflush], 0
        pop     es
        pop     ds
        pop     di
        pop     si
        pop     dx
        pop     cx
        pop     bx
        pop     ax
.r0:    ret

%include "src/fmkj.asm"
