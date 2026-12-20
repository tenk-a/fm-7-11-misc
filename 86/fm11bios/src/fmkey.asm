; fmkey.asm - the keyboard of the unified shim (fmbios.asm): FM-11 key codes -> PC/AT (DOS/V, 106 keys) scan codes and shift flags
; resident at KEYM (1KB above BOUNCE), read by s_boot (fmcon.asm) at the init

KHOLD   equ     6

k_key:  cmp     byte [kdir], 2
        je      .ink
        mov     dx, 0FD00h
        cmp     byte [kdir], 0
        jne     .d
        cmp     byte [kmask], 10h
        jne     .d
        in      al, dx
        cmp     al, 2
        jb      .d
        mov     byte [kdir], 2
        jmp     short .ink
.d:     mov     dl, 3
        in      al, dx
        test    al, 40h
        jz      .sub
        mov     dl, 0
        in      al, dx
        mov     ah, al
        inc     dx
        in      al, dx
        cmp     byte [kdir], 0
        jne     k_x
        or      ah, ah
        jnz     .lk
        call    k_x
        jc      .r
        mov     byte [kdir], 1
        push    ax
        mov     al, 90h
        call    kmsk
        pop     ax
        clc
.r:     ret
.lk:    mov     byte [kdir], 2
        mov     al, 10h
        call    kmsk
        stc
        ret
.sub:   call    k_age
        cmp     byte [kdir], 0
        jne     .none
        push    ds
        xor     bx, bx
        mov     ds, bx
        mov     al, [46Ch]
        pop     ds
        ror     al, 1
        and     al, 80h
        or      al, 10h
        call    kmsk
        jmp     short .q
.ink:   call    k_age
.q:     call    subkey
        jc      .none
        xor     ah, ah
        or      al, al
        jz      .none
        cmp     byte [kpf], 0
        je      .n
        mov     [kpf], ah
        inc     ah
        jmp     short k_x
.n:     cmp     al, 0FFh
        jne     .c
        mov     [kpf], al
.none:   stc
        ret
.c:     mov     bx, kinkt
.l:     cmp     al, [bx]
        je      .f
        inc     bx
        inc     bx
        cmp     bx, kinkt + 10
        jb      .l
        jmp     short k_x
.f:     mov     al, [bx + 1]
        inc     ah

k_x:    xor     bx, bx
        test    ah, 2
        jnz     .no
        test    ah, 1
        jnz     .spc
        or      al, al
        js      .hi
        cmp     al, 20h
        jae     .asc
        mov     si, kctl
.c:     cmp     al, [si]
        je      .cf
        inc     si
        inc     si
        cmp     si, kctl + 8
        jb      .c
        mov     bl, al
        mov     ah, [kasc + bx + 20h]
        mov     bl, 4
        jmp     short .m
.cf:    mov     ah, [si + 1]
        jmp     short .set
.asc:   cmp     al, 7Fh
        jne     .a
        mov     ah, 0Eh
        mov     bl, 4
        jmp     short .set
.a:     mov     bl, al
        mov     ah, [kasc + bx - 20h]
        mov     bl, 0
.sh:    or      ah, ah
        jns     .set
        mov     bl, 2
.m:     and     ah, 7Fh
        jmp     short .set
.hi:    mov     bl, al
        cmp     al, 0A0h
        jb      .g
        je      .no
        cmp     al, 0E0h
        jae     .g
        mov     ah, [kkana + bx - 0A1h]
        mov     bl, 0
        jmp     short .sh
.g:     and     bl, 3Fh
        test    al, 40h
        jnz     .g1
        and     bl, 1Fh
.g1:    mov     ah, [kgra + bx]
        mov     bl, 8
        xor     al, al
        or      ah, ah
        jz      .no
.set:   mov     [kbscan], ah
        push    ds
        xor     cx, cx
        mov     ds, cx
        and     byte [417h], 0F0h
        or      [417h], bl
        mov     cx, [46Ch]
        pop     ds
        mov     [ktick], cx
        clc
        ret
.no:    stc
        ret
.spc:   mov     ah, al
        and     al, 1Fh
        jz      .no
        test    ah, 20h
        jz      .s1
        mov     bl, 2
.s1:    test    ah, 40h
        jz      .s2
        or      bl, 4
.s2:    cmp     al, 0Ah
        ja      .nav
        add     al, 3Ah
        or      bl, bl
        jz      .s3
        add     al, 19h
        test    bl, 4
        jz      .s3
        add     al, 0Ah
.s3:    mov     ah, al
        jmp     short .z
.nav:   sub     al, 0Dh
        jb      .no
        cmp     al, 12
        ja      .no
        mov     si, knav
        test    bl, 4
        jz      .n1
        mov     si, knavc
.n1:    cbw
        add     si, ax
        mov     ah, [si]
        or      ah, ah
        jz      .no
.z:     xor     al, al
        jmp     short .set

k_age:  push    ds
        xor     bx, bx
        mov     ds, bx
        mov     bx, [46Ch]
        sub     bx, [cs:ktick]
        cmp     bx, KHOLD
        jb      .r
        and     byte [417h], 0F0h
.r:     pop     ds
        ret

k_brk:  mov     dx, 0FD04h
        in      al, dx
        and     al, 2
        cmp     al, [kbrk]
        mov     [kbrk], al
        jbe     .r
        push    bx
        push    cx
        push    si
        push    di
        push    bp
        push    es
        xor     ax, ax
        mov     [kbchar], ax
        inc     ax
        mov     [kbvalid], al
        int     1Bh
        pop     es
        pop     bp
        pop     di
        pop     si
        pop     cx
        pop     bx
.r:     ret

kmsk:   cmp     al, [kmask]
        je      .r
        mov     [kmask], al
        push    dx
        mov     dx, 0FD02h
        out     dx, al
        pop     dx
.r:     ret

k_fn:   cmp     ah, 5
        je      .put
        cmp     ah, 0F2h
        jne     .n
        mov     al, [kdir]
        inc     ax
        ret
.n:
        cmp     ah, 2
        je      .fl
        cmp     ah, 12h
        jne     .r
.fl:    call    k_age
        push    ds
        xor     bx, bx
        mov     ds, bx
        mov     al, [417h]
        pop     ds
        cmp     ah, 12h
        jne     .r
        mov     ah, al
        shr     ah, 1
        shr     ah, 1
        and     ah, 3
.r:     ret
.put:   mov     al, 1
        cmp     byte [kbvalid], 0
        jne     .r
        mov     [kbchar], cl
        mov     [kbscan], ch
        mov     [kbvalid], al
        dec     ax
        ret

k_init: push    ax
        push    bx
        push    cx
        push    dx
        push    si
        push    ds
        push    cs
        pop     ds
        mov     bl, 1
.l:     mov     [kpfc + 1], bl
        mov     [kpfc + 4], bl
        mov     si, kpfc
        mov     cx, 5
        call    subcmd
        inc     bl
        cmp     bl, 11
        jb      .l
        pop     ds
        pop     si
        pop     dx
        pop     cx
        pop     bx
        pop     ax
        ret

kinkt:  db      1Ch, 19h, 1Dh, 18h, 1Eh, 16h, 1Fh, 17h, 7Fh, 14h
kctl:   db      08h, 0Eh, 09h, 0Fh, 0Dh, 1Ch, 1Bh, 01h
knav:   db      79h, 7Bh, 0, 52h, 49h, 4Fh, 51h, 53h, 47h, 48h, 50h, 4Bh, 4Dh
knavc:  db      79h, 7Bh, 0, 92h, 84h, 75h, 76h, 93h, 77h, 8Dh, 91h, 73h, 74h
%define S(x) ((x) | 80h)
kasc:   db      39h, S(02h), S(03h), S(04h), S(05h), S(06h), S(07h), S(08h), S(09h), S(0Ah), S(28h), S(27h), 33h, 0Ch, 34h, 35h
        db      0Bh, 02h, 03h, 04h, 05h, 06h, 07h, 08h, 09h, 0Ah, 28h, 27h, S(33h), S(0Ch), S(34h), S(35h)
        db      1Ah, S(1Eh), S(30h), S(2Eh), S(20h), S(12h), S(21h), S(22h), S(23h), S(17h), S(24h), S(25h), S(26h), S(32h), S(31h), S(18h)
        db      S(19h), S(10h), S(13h), S(1Fh), S(14h), S(16h), S(2Fh), S(11h), S(2Dh), S(15h), S(2Ch), 1Bh, 7Dh, 2Bh, 0Dh, S(73h)
        db      S(1Ah), 1Eh, 30h, 2Eh, 20h, 12h, 21h, 22h, 23h, 17h, 24h, 25h, 26h, 32h, 31h, 18h
        db      19h, 10h, 13h, 1Fh, 14h, 16h, 2Fh, 11h, 2Dh, 15h, 2Ch, S(1Bh), S(7Dh), S(2Bh), S(0Dh)
kkana:  db      S(34h), S(1Bh), S(2Bh), S(33h), S(35h), S(0Bh), S(04h), S(12h), S(05h), S(06h), S(07h), S(08h), S(09h), S(0Ah), S(2Ch)
        db      7Dh, 04h, 12h, 05h, 06h, 07h, 14h, 22h, 23h, 28h, 30h, 2Dh, 20h, 13h, 19h, 2Eh
        db      10h, 1Eh, 2Ch, 11h, 1Fh, 16h, 17h, 02h, 33h, 25h, 21h, 2Fh, 03h, 0Dh, 0Ch, 24h
        db      31h, 2Bh, 35h, 32h, 08h, 09h, 0Ah, 18h, 26h, 34h, 27h, 73h, 0Bh, 15h, 1Ah, 1Bh
kgra:   db      2Ch, 2Dh, 2Eh, 2Fh, 30h, 31h, 32h, 33h, 34h, 27h, 1Ah, 83h, 82h, 19h, 26h, 0
        db      0, 0, 0, 0, 28h, 1Eh, 1Fh, 35h, 0, 0, 0, 0, 14h, 15h, 22h, 23h
        db      0, 0, 0, 0, 12h, 13h, 20h, 21h, 17h, 18h, 24h, 25h, 2Bh, 1Bh, 0, 0
        db      16h, 0, 7Ch, 7Dh, 7Eh, 7Fh, 80h, 81h, 11h, 78h, 79h, 7Ah, 7Bh, 10h, 0, 0
        times   1000 - ($ - $$) db 0
kdir:   db      0
kmask:  db      10h
kpf:    db      0
ktick:  dw      0
kpfc:   db      2Ah, 0, 2, 0FFh, 0
kbrk:   db      2
