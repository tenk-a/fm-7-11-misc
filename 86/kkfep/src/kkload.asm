; kkload.asm: read KKDIC.DIC (KKD1); blocks in EMS, in memory or read on demand

dic_load:
        mov     [dl_lim], di
        mov     word [dic_eblk], 0
        mov     byte [dic_ebank], 0
        mov     byte [dic_disk], 0
        mov     word [ems_n], 0
        mov     byte [dl_keep], 0
        mov     word [dl_tp], 0
        mov     byte [dl_err], 1
        mov     ax, 3D00h
        int     21h
        jc      .r
        mov     [dl_h], ax
        mov     byte [dl_err], 2
        mov     bx, ax
        mov     ax, [dic_seg]
        push    ds
        mov     ds, ax
        xor     dx, dx
        mov     cx, 256
        mov     ah, 3Fh
        int     21h
        pop     ds
        jc      .cl
        cmp     ax, 256
        jne     .cl
        mov     es, [dic_seg]
        cmp     word [es:0], 'KK'
        jne     .cl
        cmp     word [es:2], 'D1'
        jne     .cl
        cmp     byte [es:4], 1
        jne     .cl
        cmp     byte [es:5], 10
        jne     .cl
        cmp     byte [es:13], 4
        jne     .cl
        mov     ax, [es:6]
        mov     [dl_nb], ax
        mov     ax, [es:10]
        mov     cl, 4
        shl     ax, cl
        mov     [dl_dp], ax
        cmp     ax, 16
        jb      .cl
        mov     byte [dl_err], 3
        add     ax, [dic_seg]
        jc      .cl
        cmp     ax, [dl_lim]
        ja      .cl
        mov     byte [dl_err], 2
        mov     ax, [dic_seg]
        add     ax, 16
        mov     dx, [dl_dp]
        sub     dx, 16
        call    dl_read
        jc      .cl
        call    dl_choose
        mov     [dl_wd], al
        call    em_load
        jc      .cl
        mov     ax, [dic_seg]
        add     ax, [dl_dp]
        mov     [dc_seg], ax
        mov     ax, [dl_nb]
        cmp     ax, [dic_eblk]
        jbe     .mem
        cmp     byte [dl_wd], 0
        je      .mem
        mov     ax, [dl_dp]
        mov     [dl_tp], ax
        call    dc_init
        jc      .mem
        mov     ax, [dl_tp]
        add     ax, [dic_seg]
        mov     di, [dl_lim]
        call    dk_open
        jc      .mem
        sub     ax, [dic_seg]
        mov     [dl_tp], ax
        mov     byte [dic_disk], 1
        jmp     short .ok
.mem:   mov     byte [dl_err], 3
        mov     ax, [dl_dp]
        mov     [dl_tp], ax
        cmp     byte [dic_ebank], 0
        je      .m1
        call    dc_init
        jc      .cl
.m1:    mov     dx, [dl_nb]
        sub     dx, [dic_eblk]
        cmp     dx, 400h
        jae     .cl
        mov     cl, 6
        shl     dx, cl
        mov     ax, [dl_tp]
        add     ax, [dic_seg]
        mov     [dl_s0], ax
        add     ax, dx
        jc      .cl
        cmp     ax, [dl_lim]
        ja      .cl
        add     [dl_tp], dx
        mov     byte [dl_err], 2
        mov     ax, [dl_s0]
        call    dl_read
        jc      .cl
        mov     ax, [dic_eblk]
        mov     cl, 6
        shl     ax, cl
        neg     ax
        add     ax, [dl_s0]
        mov     [dic_cseg], ax
.ok:    mov     byte [dl_err], 0
        mov     ax, [dl_nb]
        mov     [dic_nblk], ax
.cl:    cmp     byte [dl_keep], 0
        jne     .kp
        mov     bx, [dl_h]
        mov     ah, 3Eh
        int     21h
.kp:    cmp     byte [dl_err], 0
        je      .r
        call    ems_drop
        mov     word [dic_eblk], 0
        mov     byte [dic_disk], 0
.r:     mov     ax, [dic_seg]
        add     ax, [dl_tp]
        cmp     byte [dl_err], 1
        cmc
        ret

dc_init:
        mov     cx, 16
        mov     bx, dc_tag
.t:     mov     word [bx], 0FFFFh
        add     bx, 2
        loop    .t
        mov     ax, [dic_nc]
        mov     cl, 6
        shl     ax, cl
        add     ax, [dl_tp]
        mov     [dl_tp], ax
        add     ax, [dic_seg]
        cmp     [dl_lim], ax
        ret

em_load:
        mov     ax, [dic_eblk]
        or      ax, ax
        jz      .ok
        cmp     byte [dic_ebank], 0
        jne     .bk
        mov     cl, 6
        shl     ax, cl
        mov     dx, ax
        mov     ax, [dic_eseg]
        jmp     dl_read
.bk:    mov     [dl_r], ax
        mov     word [dl_pg], 0
.l:     cmp     word [dl_r], 0
        je      .ok
        mov     ax, [dl_pg]
        call    em_map
        jc      .x
        mov     dx, [dl_r]
        cmp     dx, 16
        jbe     .n
        mov     dx, 16
.n:     sub     [dl_r], dx
        mov     cl, 6
        shl     dx, cl
        push    word [dl_r]
        mov     ax, [ems_fseg]
        call    dl_read
        pop     word [dl_r]
        pushf
        call    em_unmap
        popf
        jc      .x
        inc     word [dl_pg]
        jmp     short .l
.ok:    clc
.x:     ret

dl_read:
        mov     [dl_s], ax
        mov     [dl_r], dx
.rl:    mov     ax, [dl_r]
        or      ax, ax
        jz      .x
        cmp     ax, 800h
        jbe     .r1
        mov     ax, 800h
.r1:    mov     [dl_c], ax
        mov     cl, 4
        shl     ax, cl
        mov     cx, ax
        mov     ax, [dl_s]
        mov     bx, [dl_h]
        push    ds
        mov     ds, ax
        xor     dx, dx
        mov     ah, 3Fh
        int     21h
        pop     ds
        jc      .x
        cmp     ax, cx
        jne     .bad
        mov     ax, [dl_c]
        add     [dl_s], ax
        sub     [dl_r], ax
        jmp     short .rl
.bad:   stc
.x:     ret

ems_take:
        mov     [ems_want], ax
        mov     word [ems_n], 0
        cld
        mov     ax, 3567h
        int     21h
        mov     di, 0Ah
        mov     si, emsname
        mov     cx, 8
        repe    cmpsb
        jne     .r0
        mov     ah, 42h
        int     67h
        or      ah, ah
        jnz     .r0
        mov     ax, [ems_want]
        cmp     ax, bx
        jbe     .w1
        mov     ax, bx
.w1:    cmp     ax, [ems_max]
        jbe     .w2
        mov     ax, [ems_max]
.w2:    mov     [ems_n], ax
        cmp     byte [ems_fix], 0
        je      .bk
.al:    mov     bx, [ems_n]
        or      bx, bx
        jz      .r0
        mov     ah, 43h
        int     67h
        or      ah, ah
        jnz     .r0
        mov     [ems_h], dx
        xor     cx, cx
.p:     mov     al, cl
        mov     ah, 44h
        xor     bx, bx
        mov     dx, [ems_h]
        int     67h
        or      ah, ah
        jz      .pf
        inc     cx
        cmp     cx, 64
        jb      .p
        call    ems_drop
        jmp     short .r0
.pf:    mov     [ems_p0], cx
        mov     bx, 1
.m:     cmp     bx, [ems_n]
        jae     .ok
        mov     ax, [ems_p0]
        add     ax, bx
        mov     ah, 44h
        mov     dx, [ems_h]
        push    bx
        int     67h
        pop     bx
        or      ah, ah
        jnz     .sh
        inc     bx
        jmp     short .m
.sh:    push    bx
        call    ems_drop
        pop     bx
        mov     [ems_n], bx
        jmp     short .al
.ok:    mov     ah, 41h
        int     67h
        or      ah, ah
        jnz     .fr
        mov     ax, [ems_p0]
        mov     cl, 10
        shl     ax, cl
        add     ax, bx
        mov     [dic_eseg], ax
        mov     ax, [ems_n]
        ret
.bk:    mov     bx, [ems_n]
        or      bx, bx
        jz      .r0
        mov     ah, 43h
        int     67h
        or      ah, ah
        jnz     .r0
        mov     [ems_h], dx
        mov     ah, 41h
        int     67h
        or      ah, ah
        jnz     .fr
        mov     [ems_fseg], bx
        mov     byte [dic_ebank], 1
        mov     ax, [ems_n]
        ret
.fr:    call    ems_drop
.r0:    mov     word [ems_n], 0
        xor     ax, ax
        ret

ems_drop:
        mov     byte [dic_ebank], 0
        cmp     word [ems_n], 0
        je      .r
        mov     dx, [ems_h]
        mov     ah, 45h
        int     67h
        mov     word [ems_n], 0
.r:     ret

em_map:
        push    ax
        mov     dx, [ems_h]
        mov     ah, 47h
        int     67h
        pop     bx
        or      ah, ah
        jnz     .f
        mov     ax, 4400h
        mov     dx, [ems_h]
        int     67h
        or      ah, ah
        jz      .r
        call    em_unmap
.f:     stc
.r:     ret

em_unmap:
        mov     dx, [ems_h]
        mov     ah, 48h
        int     67h
        ret

em_read:
        push    es
        push    ax
        mov     cl, 4
        shr     ax, cl
        call    em_map
        pop     si
        pop     es
        jc      .x
        and     si, 15
        mov     cl, 10
        shl     si, cl
        xor     di, di
        mov     cx, 512
        push    ds
        mov     ds, [ems_fseg]
        cld
        rep     movsw
        pop     ds
        call    em_unmap
        clc
.x:     ret

dic_blk:
        cmp     ax, [dic_eblk]
        jb      .e
        cmp     byte [dic_disk], 0
        jne     .d
        mov     dx, [dic_cseg]
        jmp     short .m
.e:     cmp     byte [dic_ebank], 0
        jne     .d
        mov     dx, [dic_eseg]
.m:     mov     cl, 6
        shl     ax, cl
        add     ax, dx
        mov     es, ax
        clc
        ret
.d:     inc     word [dc_clk]
        xor     bx, bx
        xor     si, si
        xor     dx, dx
.l:     mov     cx, bx
        shr     cx, 1
        cmp     cx, [dic_nc]
        jae     .miss
        cmp     [dc_tag + bx], ax
        je      .hit
        mov     cx, [dc_clk]
        sub     cx, [dc_age + bx]
        cmp     cx, dx
        jb      .nx
        mov     dx, cx
        mov     si, bx
.nx:    add     bx, 2
        jmp     short .l
.miss:  mov     bx, si
        mov     word [dc_tag + bx], 0FFFFh
        push    ax
        push    bx
        call    dc_es
        pop     bx
        pop     ax
        push    ax
        push    bx
        cmp     ax, [dic_eblk]
        jb      .me
        call    dk_read
        jmp     short .mr
.me:    call    em_read
.mr:    pop     bx
        pop     ax
        jc      .x
        mov     [dc_tag + bx], ax
.hit:   mov     ax, [dc_clk]
        mov     [dc_age + bx], ax
        call    dc_es
        clc
.x:     ret

dc_es:
        mov     ax, bx
        mov     cl, 5
        shl     ax, cl
        add     ax, [dc_seg]
        mov     es, ax
        ret

emsname: db     'EMMXXXX0'
ems_max: dw     0FFFFh

        section .bss
dic_disk        resb    1
dic_ebank       resb    1
ems_fix         resb    1
dic_nc          resw    1
dc_seg          resw    1
dc_clk          resw    1
dc_tag          resw    16
dc_age          resw    16
dl_lim          resw    1
dl_h            resw    1
dl_nb           resw    1
dl_dp           resw    1
dl_tp           resw    1
dl_s            resw    1
dl_r            resw    1
dl_c            resw    1
dl_s0           resw    1
dl_pg           resw    1
dl_err          resb    1
dl_keep         resb    1
dl_wd           resb    1
ems_want        resw    1
ems_n           resw    1
ems_h           resw    1
ems_p0          resw    1
ems_fseg        resw    1
        section .text
