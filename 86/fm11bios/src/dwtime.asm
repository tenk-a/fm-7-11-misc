; DWTIME - set the DOS date and time from a DriveWire host (OP_TIME), errorlevel 1 if none answers

        bits    16
        cpu     8086
        org     100h

SIOD    equ     0FD06h
SIOC    equ     0FD07h
OP_TIME equ     23h
%ifndef WAITT
%define WAITT 18                        ; the time-out in BIOS ticks (about 1 s)
%endif

start:  mov     ah, 3                   ; the RS-232C is the console (REM FM11=... SERIAL): INT 14h times out, leave it alone
        xor     dx, dx
        int     14h
        test    ah, 80h
        jnz     fail
        mov     dx, SIOC                ; 00h x 3, reset, 8N1 x16, RTS DTR RxE TxE (as FMDW.SYS)
        xor     al, al
        out     dx, al
        out     dx, al
        out     dx, al
        mov     al, 42h
        out     dx, al
        mov     al, 4Eh
        out     dx, al
        mov     al, 27h
        out     dx, al
.drain: call    rx_short
        jnc     .drain
        mov     al, OP_TIME
        call    tx
        jc      fail
        mov     di, tbuf
        mov     cx, 6
.rd:    call    rx
        jc      fail
        mov     [di], al
        inc     di
        loop    .rd
        mov     al, [tbuf + 1]          ; month 1-12, day 1-31, hour 0-23, minute and second 0-59, year from 1980
        dec     al
        cmp     al, 12
        jae     bad
        mov     al, [tbuf + 2]
        dec     al
        cmp     al, 31
        jae     bad
        cmp     byte [tbuf + 3], 24
        jae     bad
        cmp     byte [tbuf + 4], 60
        jae     bad
        cmp     byte [tbuf + 5], 60
        jae     bad
        mov     al, [tbuf]
        xor     ah, ah
        add     ax, 1900
        cmp     ax, 1980
        jb      bad
        mov     cx, ax
        mov     [year], ax
        mov     dh, [tbuf + 1]
        mov     dl, [tbuf + 2]
        mov     ah, 2Bh
        int     21h
        or      al, al
        jnz     bad
        mov     ch, [tbuf + 3]
        mov     cl, [tbuf + 4]
        mov     dh, [tbuf + 5]
        xor     dl, dl
        mov     ah, 2Dh
        int     21h
        or      al, al
        jnz     bad
        mov     dx, msg_ok
        mov     ah, 9
        int     21h
        mov     ax, [year]
        call    dec4
        mov     al, '-'
        call    putc
        mov     al, [tbuf + 1]
        call    dec2
        mov     al, '-'
        call    putc
        mov     al, [tbuf + 2]
        call    dec2
        mov     al, ' '
        call    putc
        mov     al, [tbuf + 3]
        call    dec2
        mov     al, ':'
        call    putc
        mov     al, [tbuf + 4]
        call    dec2
        mov     al, ':'
        call    putc
        mov     al, [tbuf + 5]
        call    dec2
        mov     dx, msg_crlf
        mov     ah, 9
        int     21h
        mov     ax, 4C00h
        int     21h
bad:    mov     dx, msg_bad
        mov     ah, 9
        int     21h
fail:   mov     ax, 4C01h
        int     21h

; AL -> the USART; CF = it never became ready (about 1 s)
tx:     push    ax
        call    tstart
.w:     mov     dx, SIOC
        in      al, dx
        test    al, 1
        jnz     .s
        call    twait
        jnc     .w
        pop     ax
        stc
        ret
.s:     pop     ax
        mov     dx, SIOD
        out     dx, al
        clc
        ret

; the USART -> AL; CF = nothing within about 1 s
rx:     push    bx
        call    tstart
.w:     mov     dx, SIOC
        in      al, dx
        test    al, 2
        jnz     .g
        call    twait
        jnc     .w
        pop     bx
        stc
        ret
.g:     mov     dx, SIOD
        in      al, dx
        pop     bx
        clc
        ret

; a byte that is already waiting -> AL; CF = none (used to throw away old input)
rx_short:
        mov     cx, 2000
.w:     mov     dx, SIOC
        in      al, dx
        test    al, 2
        jnz     .g
        loop    .w
        stc
        ret
.g:     mov     dx, SIOD
        in      al, dx
        clc
        ret

; the start of a wait: BX = the tick.  AX, DX changed
tstart: call    tick
        mov     bx, dx
        mov     word [dcnt], 0
        mov     byte [dcnt + 2], 4
        ret

; CF = the wait is over: WAITT ticks, or the tick has not moved in 2^18 polls (no clock).  AX, DX changed
twait:  call    tick
        sub     dx, bx
        jnz     .m
        dec     word [dcnt]
        jnz     .c
        dec     byte [dcnt + 2]
        jnz     .c
        stc
        ret
.m:     cmp     dx, WAITT
        cmc
        ret
.c:     clc
        ret

; DX = the low word of the BIOS tick count.  AX, CX changed
tick:   push    cx
        xor     ah, ah
        int     1Ah
        pop     cx
        ret

putc:   mov     dl, al
        mov     ah, 2
        int     21h
        ret

dec2:   aam
        add     ax, 3030h
        push    ax
        mov     al, ah
        call    putc
        pop     ax
        jmp     putc

dec4:   xor     dx, dx
        mov     bx, 100
        div     bx
        push    dx
        call    dec2
        pop     ax
        jmp     dec2

msg_ok:   db    'DriveWire date and time: $'
msg_crlf: db    13, 10, '$'
msg_bad:  db    'DriveWire: the date or time from the host is not valid', 13, 10, '$'
year:     dw    0
dcnt:     db    0, 0, 0
tbuf:     times 6 db 0
