; RS232T - FM-11 EX/BS: USART 0 receive monitor / DriveWire probe (MS-DOS .COM)
;   RS232T      echo the received bytes to the screen and the host, ESC quits
;   RS232T D    send OP_READEX (drive 0, LSN 0) and check the host's answer

        cpu     8086
        org     100h

SIOD    equ     0FD06h
SIOC    equ     0FD07h

start:  cld
        mov     si, 81h
.sk:    lodsb
        cmp     al, ' '
        je      .sk
        and     al, 0DFh
        cmp     al, 'D'
        jne     monitor
        jmp     dwprobe

sio_cmds:
        push    ax
        push    dx
        mov     dx, SIOC
        xor     al, al
        out     dx, al
        out     dx, al
        out     dx, al
        mov     al, 42h
        out     dx, al
        mov     al, 4Eh
        out     dx, al
        mov     al, 37h
        out     dx, al
        pop     dx
        pop     ax
        ret

sio_chk:
        push    ax
        push    dx
        mov     dx, SIOC
        in      al, dx
        and     al, 80h
        mov     ah, [inited]
        or      al, 1
        mov     [inited], al
        test    ah, 1
        jz      .go
        not     ah
        and     al, ah
        test    al, 80h
        jz      .r
.go:    call    sio_cmds
.r:     pop     dx
        pop     ax
        ret

tx:     push    cx
        push    dx
        mov     ah, al
        call    sio_chk
        mov     dx, SIOC
        xor     cx, cx
.w:     in      al, dx
        test    al, 1
        jnz     .s
        loop    .w
        stc
        jmp     short .r
.s:     mov     al, ah
        mov     dx, SIOD
        out     dx, al
        clc
.r:     pop     dx
        pop     cx
        ret

rx:     push    cx
        push    dx
        call    sio_chk
        mov     dx, SIOC
        xor     cx, cx
.w:     in      al, dx
        test    al, 2
        jnz     .g
        loop    .w
        stc
        jmp     short .r
.g:     mov     ah, al
        and     ah, 38h
        or      [err], ah
        mov     [stat], al
        mov     dx, SIOD
        in      al, dx
        clc
.r:     pop     dx
        pop     cx
        ret

nib:    add     al, '0'
        cmp     al, '9'
        jbe     .o
        add     al, 7
.o:     stosb
        ret

hex2:   push    ax
        push    cx
        mov     ah, al
        mov     cl, 4
        shr     al, cl
        call    nib
        mov     al, ah
        and     al, 0Fh
        call    nib
        pop     cx
        pop     ax
        ret

hex4:   push    ax
        mov     al, ah
        call    hex2
        pop     ax
        call    hex2
        ret

cpy:    lodsb
        or      al, al
        jz      .r
        stosb
        jmp     cpy
.r:     ret

puts:   mov     ah, 9
        int     21h
        ret

emit_con:
        mov     dx, line
        jmp     puts

emit:   call    emit_con
        mov     si, line
.l:     lodsb
        cmp     al, '$'
        je      .r
        call    tx
        jmp     .l
.r:     ret

endline:
        mov     al, 0Dh
        stosb
        mov     al, 0Ah
        stosb
        mov     al, '$'
        stosb
        ret

monitor:
        mov     dx, msg_mon
        call    puts
        mov     si, msg_ready
.rd:    lodsb
        cmp     al, '$'
        je      .idle
        call    tx
        jmp     .rd
.idle:  mov     ah, 0Bh
        int     21h
        or      al, al
        jz      .nokey
        mov     ah, 7
        int     21h
        cmp     al, 1Bh
        je      .quit
.nokey: mov     byte [err], 0
        mov     word [sum], 0
        call    rx
        jc      .idle
        xor     bx, bx
.got:   cmp     bx, 1024
        jae     .skip
        mov     [rxbuf + bx], al
.skip:  inc     bx
        xor     ah, ah
        add     [sum], ax
        call    rx
        jnc     .got
        mov     di, line
        mov     si, s_rx
        call    cpy
        mov     ax, bx
        call    hex4
        mov     si, s_s
        call    cpy
        mov     ax, [sum]
        call    hex4
        mov     si, s_e
        call    cpy
        mov     al, [err]
        call    hex2
        mov     si, s_t
        call    cpy
        mov     al, [stat]
        call    hex2
        mov     al, ':'
        stosb
        mov     cx, bx
        cmp     cx, 8
        jbe     .n
        mov     cx, 8
.n:     mov     si, rxbuf
.h:     mov     al, ' '
        stosb
        lodsb
        call    hex2
        loop    .h
        call    endline
        call    emit
        jmp     .idle
.quit:  mov     ax, 4C00h
        int     21h

dwprobe:
        mov     dx, msg_dw
        call    puts
        mov     byte [err], 0
        mov     word [sum], 0
        mov     si, req
        mov     cx, 5
.q:     lodsb
        call    tx
        jc      .txto
        loop    .q
        mov     di, secbuf
        xor     bx, bx
.r:     call    rx
        jc      .short
        stosb
        xor     ah, ah
        add     [sum], ax
        inc     bx
        cmp     bx, 256
        jb      .r
        mov     al, [sum + 1]
        call    tx
        mov     al, [sum]
        call    tx
        call    rx
        jc      .nores
        mov     [res], al
        mov     di, line
        mov     si, s_ok
        call    cpy
        mov     ax, [sum]
        call    hex4
        mov     si, s_e
        call    cpy
        mov     al, [err]
        call    hex2
        mov     si, s_res
        call    cpy
        mov     al, [res]
        call    hex2
        call    endline
        call    emit_con
        mov     di, line
        mov     si, s_first
        call    cpy
        mov     si, secbuf
        mov     cx, 16
.h:     lodsb
        call    hex2
        mov     al, ' '
        stosb
        loop    .h
        call    endline
        jmp     emit_con
.txto:  mov     dx, msg_txto
        jmp     puts
.nores: mov     dx, msg_nores
        jmp     puts
.short: mov     di, line
        mov     si, s_short
        call    cpy
        mov     ax, bx
        call    hex4
        mov     si, s_e
        call    cpy
        mov     al, [err]
        call    hex2
        mov     si, s_t
        call    cpy
        mov     dx, SIOC
        in      al, dx
        call    hex2
        call    endline
        call    emit_con
        mov     dx, msg_hint
        jmp     puts

req:    db      0D2h, 0, 0, 0, 0
msg_mon:   db   'RS232T: USART 0 monitor. The host sees FM11 RS232 TEST READY. ESC quits.', 13, 10, '$'
msg_ready: db   'FM11 RS232 TEST READY', 13, 10, '$'
msg_dw:    db   'DriveWire probe: OP_READEX drive 0 LSN 0', 13, 10, '$'
msg_txto:  db   'TX TIMEOUT: TxRDY never set (USART/cable/DSR)', 13, 10, '$'
msg_nores: db   'NO RESULT BYTE after the sum (host stopped answering)', 13, 10, '$'
msg_hint:  db   'No answer: check the host (drivewire -p COMn -b 9600 -0 IMG), the cable, the speed.', 13, 10, '$'
s_rx:   db      'RX ', 0
s_s:    db      ' S=', 0
s_e:    db      ' E=', 0
s_t:    db      ' T=', 0
s_ok:   db      'OK 256 bytes S=', 0
s_res:  db      ' result=', 0
s_first: db     'first 16: ', 0
s_short: db     'NO ANSWER: bytes=', 0
inited: db      0
err:    db      0
stat:   db      0
res:    db      0
sum:    dw      0

        absolute $
rxbuf:  resb    1024
line:   resb    160
secbuf: resb    256
