; boot86probe - boot sector probe: prints registers and start IP

        bits    16
        org     0

SAVE    equ     400h
LINE    equ     500h

start:  cli
        mov     bp, ax
        mov     di, es
        mov     ax, 1000h
        mov     es, ax
        mov     [es:SAVE+2], bx
        mov     [es:SAVE+4], cx
        mov     [es:SAVE+6], dx
        mov     [es:SAVE+0], bp
        mov     [es:SAVE+14], di
        mov     [es:SAVE+12], ds
        mov     [es:SAVE+8], ss
        mov     [es:SAVE+10], sp
        mov     ax, cs
        mov     [es:SAVE+16], ax
        call    .n
.n:     pop     si
        sub     si, .n - start
        mov     [es:SAVE+18], si
        push    cs
        pop     ds
        mov     ax, [si+100h]
        mov     [es:SAVE+20], ax
        mov     ax, [si+180h]
        mov     [es:SAVE+22], ax
        mov     ax, [si+200h]
        mov     [es:SAVE+24], ax
        mov     ax, [si+300h]
        mov     [es:SAVE+26], ax
        mov     ax, [si+400h]
        mov     [es:SAVE+28], ax
        mov     ax, [si+800h]
        mov     [es:SAVE+30], ax
        xor     di, di
        mov     cx, 256
        cld
        rep     movsw
        jmp     1000h:main

main:   mov     ax, 1000h
        mov     ds, ax
        mov     ss, ax
        mov     sp, 3F0h
        mov     si, cmd_erase
        mov     cx, 3
        call    subcmd
        mov     di, LINE + 2
        mov     si, names
        mov     bx, SAVE
        mov     cx, 16
.l:     movsb
        movsb
        mov     al, '='
        stosb
        mov     ax, [bx]
        add     bx, 2
        call    hex16
        mov     al, ' '
        stosb
        loop    .l
        mov     al, 0Dh
        stosb
        mov     cx, di
        sub     cx, LINE + 2
        mov     byte [LINE], 03h
        mov     [LINE + 1], cl
        mov     si, LINE
        add     cx, 2
        call    subcmd
.h:     jmp     short .h

hex16:  push    ax
        mov     al, ah
        call    hex8
        pop     ax
hex8:   push    ax
        shr     al, 4
        call    nib
        pop     ax
        and     al, 0Fh
nib:    add     al, '0'
        cmp     al, '9'
        jbe     .o
        add     al, 7
.o:     stosb
        ret

subcmd: mov     dx, 0FD05h
.w1:    in      al, dx
        test    al, 80h
        jnz     .w1
        mov     al, 80h
        out     dx, al
.w2:    in      al, dx
        test    al, 80h
        jz      .w2
        mov     dx, 0FC80h
        xor     al, al
        out     dx, al
        inc     dx
        out     dx, al
        inc     dx
.c:     lodsb
        out     dx, al
        inc     dx
        loop    .c
        mov     dx, 0FD05h
        xor     al, al
        out     dx, al
        ret

cmd_erase: db   02h, 0, 7
names:  db      'AXBXCXDXSSSPDSESCSIP'
        db      '1.2.3.4.5.6.'
