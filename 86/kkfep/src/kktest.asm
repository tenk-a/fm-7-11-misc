; kktest.asm: KKTEST.COM DIC KEYS [K] [Dn] [E[n]] - kkref -b key files through the asm engine
; (K: keep learning, Dn: read blocks from the file with n cache slots, E: EMS up to n pages)
        bits    16
        cpu     8086
        org     100h

        jmp     start

%include "kkeng.asm"
%include "kkload.asm"
%include "kktab.inc"

start:
        mov     sp, t_stk_top
        mov     byte [t_keep], 0
        mov     byte [t_disk], 0
        mov     byte [t_ems], 0
        mov     byte [ems_fix], 0
        mov     word [dic_nc], 2
        mov     si, 81h
        mov     di, t_dic
        call    word_cp
        mov     di, t_keys
        call    word_cp
.op:    call    skip_sp
        cmp     al, ' '
        jb      .nk
        inc     si
        and     al, 0DFh
        cmp     al, 'K'
        jne     .od
        mov     byte [t_keep], 1
        jmp     short .op
.od:    cmp     al, 'E'
        jne     .od2
        mov     byte [t_ems], 1
        xor     dx, dx
.en:    mov     al, [si]
        sub     al, '0'
        jb      .ee
        cmp     al, 9
        ja      .ee
        inc     si
        xor     ah, ah
        push    ax
        mov     ax, 10
        mul     dx
        pop     dx
        add     dx, ax
        mov     [ems_max], dx
        jmp     short .en
.ee:    jmp     short .op
.od2:   cmp     al, 'D'
        jne     .op
        mov     byte [t_disk], 1
        mov     al, [si]
        sub     al, '0'
        jb      .op
        cmp     al, 9
        ja      .op
        inc     si
        xor     ah, ah
        mov     [dic_nc], ax
        jmp     short .op
.nk:    call    kke_init
        mov     ax, bss_end + 15
        mov     cl, 4
        shr     ax, cl
        mov     bx, cs
        add     ax, bx
        mov     [dic_seg], ax
        mov     di, [2]
        sub     di, 1000h
        mov     dx, t_dic
        call    dic_load
        jc      .ed
        cmp     byte [t_ems], 0
        je      .ld
        cmp     byte [dic_ebank], 0
        je      .ed
.ld:    mov     [t_kseg], ax
        mov     dx, t_keys
        mov     ax, 3D00h
        int     21h
        jc      .ek
        mov     bx, ax
        push    ds
        mov     ds, [t_kseg]
        xor     dx, dx
        mov     cx, 0FFF0h
        mov     ah, 3Fh
        int     21h
        pop     ds
        jc      .ek
        mov     [t_kn], ax
        mov     ah, 3Eh
        int     21h
        xor     si, si
.kl:    cmp     si, [t_kn]
        jae     .x
        mov     es, [t_kseg]
        mov     ax, [es:si]
        add     si, 2
        push    si
        cmp     ax, 0FFFFh
        je      .end
        mov     [t_k], ax
        call    kke_key
        or      ax, ax
        jnz     .n
        mov     ax, [t_k]
        cmp     ax, 100h
        jae     .n
        mov     bx, [outn]
        cmp     bx, OUTSZ
        jae     .n
        mov     [outq + bx], al
        inc     word [outn]
.n:     pop     si
        jmp     short .kl
.end:   mov     dx, outq
        mov     cx, [outn]
        mov     bx, 1
        mov     ah, 40h
        int     21h
        mov     dx, t_crlf
        mov     cx, 2
        mov     bx, 1
        mov     ah, 40h
        int     21h
        mov     word [outn], 0
        cmp     byte [t_keep], 0
        jne     .n
        call    kke_init
        jmp     short .n
.x:     call    ems_drop
        mov     ax, 4C00h
        int     21h
.ed:    mov     dx, t_mdic
        jmp     short .e
.ek:    mov     dx, t_mkeys
.e:     mov     ah, 9
        int     21h
        mov     ax, 4C01h
        int     21h

skip_sp:
        mov     al, [si]
        cmp     al, ' '
        je      .s
        cmp     al, 9
        jne     .r
.s:     inc     si
        jmp     short skip_sp
.r:     ret

dl_choose:
        cmp     byte [t_ems], 0
        je      .d
        mov     ax, [dl_nb]
        add     ax, 15
        mov     cl, 4
        shr     ax, cl
        call    ems_take
        mov     dx, [dl_nb]
        cmp     ax, [ems_want]
        jae     .p1
        mov     cl, 4
        shl     ax, cl
        mov     dx, ax
.p1:    mov     [dic_eblk], dx
.d:     mov     al, [t_disk]
        ret

dk_open:
        mov     byte [dl_keep], 1
        clc
        ret

dk_read:
        mov     dx, ax
        mov     cl, 6
        shr     ax, cl
        push    ax
        mov     cl, 10
        shl     dx, cl
        mov     ax, [dl_dp]
        mov     cl, 4
        shl     ax, cl
        pop     cx
        add     dx, ax
        adc     cx, 0
        mov     bx, [dl_h]
        mov     ax, 4200h
        int     21h
        jc      .x
        push    ds
        push    es
        pop     ds
        xor     dx, dx
        mov     cx, 1024
        mov     ah, 3Fh
        int     21h
        pop     ds
        jc      .x
        cmp     ax, 1024
        je      .x
        stc
.x:     ret

word_cp:
        call    skip_sp
.l:     mov     al, [si]
        cmp     al, ' '
        jbe     .e
        mov     [di], al
        inc     si
        inc     di
        jmp     short .l
.e:     mov     byte [di], 0
        ret

t_crlf: db      13, 10
t_mdic: db      'KKTEST: cannot load the dictionary', 13, 10, '$'
t_mkeys: db     'KKTEST: cannot read the keys', 13, 10, '$'

        section .bss
t_dic           resb    80
t_keys          resb    80
t_keep          resb    1
t_disk          resb    1
t_ems           resb    1
t_kseg          resw    1
t_kn            resw    1
t_k             resw    1
t_stk           resb    1024
t_stk_top:
bss_end:
