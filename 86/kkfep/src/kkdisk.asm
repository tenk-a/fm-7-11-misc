; kkdisk.asm: dictionary blocks straight from the disk (INT 13h, FAT12/16 cluster map)

dk_open:
        mov     [dk_free], ax
        mov     [dk_lim], di
        mov     si, dicname
        mov     di, sbuf
        push    ds
        pop     es
        mov     ah, 60h
        int     21h
        jc      .f
        cmp     word [sbuf + 1], ':' | ('\' << 8)
        jne     .f
        mov     al, [sbuf]
        and     al, 0DFh
        sub     al, 'A'
        jb      .f
        cmp     al, 3
        ja      .f
        cmp     al, 1
        jbe     .u
        cmp     byte [fm11], 0
        je      .f
.u:     mov     [dk_unit], al
        mov     ax, [dl_nb]
        shl     ax, 1
        shl     ax, 1
        mov     bx, [dl_dp]
        mov     cl, 4
        shr     bx, cl
        add     ax, bx
        add     ax, 2
        mov     cl, 3
        shr     ax, cl
        inc     ax
        mov     [dk_mapp], ax
        add     ax, [dk_free]
        mov     [dk_sbs], ax
        add     ax, 64
        mov     [dk_fts], ax
        cmp     ax, [dk_lim]
        ja      .f
        mov     word [dk_bps], 512
        mov     word [dk_spt], 8
        mov     word [dk_heads], 2
        mov     word [dk_hid], 0
        xor     ax, ax
        mov     es, [dk_sbs]
        xor     bx, bx
        call    dk_rd1
        jc      .f
        call    dk_bpb
        jc      .f
        mov     es, [dk_fts]
        xor     bx, bx
        mov     ax, [dk_res]
        mov     cx, [dk_spf]
.fl:    push    ax
        push    cx
        call    dk_rd1
        pop     cx
        pop     ax
        jc      .f
        add     bx, [dk_bps]
        inc     ax
        loop    .fl
        mov     si, sbuf + 3
        mov     word [dk_dcl], 0
.cp:    call    dk_name
        call    dk_find
        jc      .f
        mov     es, [dk_sbs]
        mov     ax, [es:bx + 1Ah]
        mov     [dk_dcl], ax
        mov     al, [es:bx + 0Bh]
        cmp     byte [si], '\'
        jne     .last
        inc     si
        test    al, 10h
        jz      .f
        jmp     short .cp
.last:  test    al, 18h
        jnz     .f
        call    dk_map
        jc      .f
        mov     es, [dk_sbs]
        xor     bx, bx
        mov     ax, [dk_cmseg]
        push    ds
        mov     ds, ax
        mov     ax, [0]
        pop     ds
        call    dk_rd1
        jc      .f
        push    ds
        mov     ds, [dic_seg]
        xor     si, si
        xor     di, di
        mov     cx, 128
        cld
        repe    cmpsw
        pop     ds
        jne     .f
        mov     ax, [dk_free]
        add     ax, [dk_mapu]
        clc
        ret
.f:     stc
        ret

dk_bpb:
        mov     es, [dk_sbs]
        mov     ax, [es:0Bh]
        mov     [dk_bps], ax
        cmp     ax, 256
        je      .b1
        cmp     ax, 512
        je      .b1
        cmp     ax, 1024
        jne     .f
.b1:    mov     cx, 1024
        xchg    ax, cx
        xor     dx, dx
        div     cx
        mov     [dk_spb], ax
        mov     al, [es:0Dh]
        xor     ah, ah
        or      ax, ax
        jz      .f
        mov     [dk_spc], ax
        mov     ax, [es:0Eh]
        mov     [dk_res], ax
        mov     ax, [es:16h]
        or      ax, ax
        jz      .f
        mov     [dk_spf], ax
        mul     word [dk_bps]
        or      dx, dx
        jnz     .f
        cmp     ax, 8000h
        ja      .f
        mov     cl, 4
        shr     ax, cl
        add     ax, [dk_fts]
        cmp     ax, [dk_lim]
        ja      .f
        mov     ax, [es:18h]
        or      ax, ax
        jz      .f
        mov     [dk_spt], ax
        mov     ax, [es:1Ah]
        or      ax, ax
        jz      .f
        mov     [dk_heads], ax
        mov     ax, [es:1Ch]
        mov     [dk_hid], ax
        mov     al, [es:10h]
        xor     ah, ah
        mul     word [dk_spf]
        add     ax, [dk_res]
        mov     [dk_root], ax
        mov     ax, [es:11h]
        mov     cl, 5
        shl     ax, cl
        add     ax, [dk_bps]
        dec     ax
        xor     dx, dx
        div     word [dk_bps]
        mov     [dk_rsec], ax
        add     ax, [dk_root]
        mov     [dk_data], ax
        mov     ax, [es:13h]
        or      ax, ax
        jnz     .t
        mov     ax, [es:20h]
        cmp     word [es:22h], 0
        je      .t
        mov     ax, 0FFFFh
.t:     sub     ax, [dk_data]
        jb      .f
        xor     dx, dx
        div     word [dk_spc]
        mov     byte [dk_f16], 0
        cmp     ax, 4085
        jb      .r
        mov     byte [dk_f16], 1
.r:     clc
        ret
.f:     stc
        ret

dk_name:
        push    ds
        pop     es
        mov     di, dk_nm
        mov     cx, 11
        mov     al, ' '
        cld
        rep     stosb
        mov     di, dk_nm
        mov     cx, 8
.n:     mov     al, [si]
        cmp     al, '.'
        je      .e
        cmp     al, '\'
        je      .x
        cmp     al, ' '
        jbe     .x
        inc     si
        jcxz    .n
        mov     [di], al
        inc     di
        dec     cx
        jmp     short .n
.e:     inc     si
        mov     di, dk_nm + 8
        mov     cx, 3
.n2:    mov     al, [si]
        cmp     al, '\'
        je      .x
        cmp     al, ' '
        jbe     .x
        inc     si
        jcxz    .n2
        mov     [di], al
        inc     di
        dec     cx
        jmp     short .n2
.x:     ret

dk_find:
        push    si
        mov     ax, [dk_dcl]
        or      ax, ax
        jnz     .sub
        mov     ax, [dk_root]
        mov     cx, [dk_rsec]
.rl:    call    dk_scan
        jnc     .y
        or      dl, dl
        jnz     .n
        inc     ax
        loop    .rl
        jmp     short .n
.sub:   mov     [dk_cl], ax
.cl:    mov     ax, [dk_cl]
        call    dk_c2s
        jc      .n
        mov     cx, [dk_spc]
.sl:    call    dk_scan
        jnc     .y
        or      dl, dl
        jnz     .n
        inc     ax
        loop    .sl
        mov     ax, [dk_cl]
        call    dk_next
        mov     [dk_cl], ax
        jmp     short .cl
.y:     pop     si
        clc
        ret
.n:     pop     si
        stc
        ret

dk_scan:
        push    ax
        push    cx
        mov     es, [dk_sbs]
        xor     bx, bx
        call    dk_rd1
        mov     dl, 1
        jc      .no
        xor     bx, bx
.l:     cmp     bx, [dk_bps]
        jae     .more
        mov     al, [es:bx]
        or      al, al
        jz      .end
        cmp     al, 0E5h
        je      .nx
        test    byte [es:bx + 0Bh], 08h
        jnz     .nx
        mov     si, dk_nm
        mov     di, bx
        mov     cx, 11
        cld
        repe    cmpsb
        je      .hit
.nx:    add     bx, 32
        jmp     short .l
.hit:   pop     cx
        pop     ax
        clc
        ret
.more:  xor     dl, dl
        jmp     short .no
.end:   mov     dl, 1
.no:    pop     cx
        pop     ax
        stc
        ret

dk_c2s:
        cmp     ax, 2
        jb      .f
        cmp     byte [dk_f16], 0
        jne     .16
        cmp     ax, 0FF0h
        jae     .f
        jmp     short .ok
.16:    cmp     ax, 0FFF0h
        jae     .f
.ok:    sub     ax, 2
        mul     word [dk_spc]
        add     ax, [dk_data]
        clc
        ret
.f:     stc
        ret

dk_next:
        push    bx
        push    es
        mov     es, [dk_fts]
        cmp     byte [dk_f16], 0
        jne     .16
        mov     bx, ax
        shr     bx, 1
        add     bx, ax
        test    al, 1
        mov     ax, [es:bx]
        jz      .ev
        mov     cl, 4
        shr     ax, cl
        jmp     short .x
.ev:    and     ax, 0FFFh
        jmp     short .x
.16:    mov     bx, ax
        shl     bx, 1
        mov     ax, [es:bx]
.x:     pop     es
        pop     bx
        ret

dk_map:
        mov     ax, [dk_free]
        mov     [dk_cmseg], ax
        mov     ax, [dk_dcl]
        mov     [dk_cl], ax
        xor     di, di
        mov     ax, [dk_mapp]
        mov     cl, 3
        shl     ax, cl
        mov     [dk_mapn], ax
.l:     mov     ax, [dk_cl]
        call    dk_c2s
        jc      .e
        mov     cx, di
        shr     cx, 1
        cmp     cx, [dk_mapn]
        jae     .e
        mov     es, [dk_cmseg]
        mov     [es:di], ax
        add     di, 2
        mov     ax, [dk_cl]
        call    dk_next
        mov     [dk_cl], ax
        jmp     short .l
.e:     mov     ax, di
        shr     ax, 1
        mov     [dk_ncl], ax
        mov     ax, [dl_dp]
        mov     cl, 4
        shl     ax, cl
        xor     dx, dx
        div     word [dk_bps]
        mov     [dk_s0], ax
        mov     ax, [dl_nb]
        mul     word [dk_spb]
        add     ax, [dk_s0]
        dec     ax
        xor     dx, dx
        div     word [dk_spc]
        cmp     ax, [dk_ncl]
        jae     .f
        mov     ax, di
        add     ax, 15
        mov     cl, 4
        shr     ax, cl
        mov     [dk_mapu], ax
        clc
        ret
.f:     stc
        ret

dk_read:
        mov     cx, [dk_spb]
        mov     [dk_j], cx
        mul     cx
        add     ax, [dk_s0]
        mov     [dk_fs], ax
        xor     bx, bx
.l:     mov     ax, [dk_fs]
        xor     dx, dx
        div     word [dk_spc]
        cmp     ax, [dk_ncl]
        jae     .bad
        mov     si, ax
        shl     si, 1
        push    es
        mov     es, [dk_cmseg]
        mov     ax, [es:si]
        pop     es
        add     ax, dx
        push    bx
        call    dk_rd1
        pop     bx
        jc      .x
        add     bx, [dk_bps]
        inc     word [dk_fs]
        dec     word [dk_j]
        jnz     .l
        clc
.x:     ret
.bad:   stc
        ret

dk_rd1:
        push    si
        add     ax, [dk_hid]
        xor     dx, dx
        div     word [dk_spt]
        inc     dl
        mov     cl, dl
        xor     dx, dx
        div     word [dk_heads]
        mov     dh, dl
        mov     ch, al
        ror     ah, 1
        ror     ah, 1
        and     ah, 0C0h
        or      cl, ah
        mov     dl, [dk_unit]
        mov     si, 3
.t:     push    cx
        push    dx
        mov     ax, 0201h
        int     13h
        pop     dx
        pop     cx
        jnc     .x
        xor     ah, ah
        int     13h
        dec     si
        jnz     .t
        stc
.x:     pop     si
        ret

        section .bss
dk_unit         resb    1
dk_f16          resb    1
dk_bps          resw    1
dk_spb          resw    1
dk_spc          resw    1
dk_spt          resw    1
dk_heads        resw    1
dk_hid          resw    1
dk_s0           resw    1
dk_ncl          resw    1
dk_cmseg        resw    1
dk_fs           resw    1
dk_j            resw    1
dk_free         resw    1
dk_lim          resw    1
dk_mapp         resw    1
dk_mapn         resw    1
dk_mapu         resw    1
dk_sbs          resw    1
dk_fts          resw    1
dk_res          resw    1
dk_spf          resw    1
dk_root         resw    1
dk_rsec         resw    1
dk_data         resw    1
dk_dcl          resw    1
dk_cl           resw    1
dk_nm           resb    11
        section .text
