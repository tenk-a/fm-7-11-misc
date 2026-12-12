; SAVESUB - save the FM-11 sub monitor ROM to a file (MS-DOS .COM)

        org     100h

SUBCTL  equ     0FD05h
SHRAM   equ     0FC80h
CHUNK   equ     0FCC0h
TOTAL   equ     20480

start:  mov     si, 81h
.sk:    lodsb
        cmp     al, ' '
        je      .sk
        cmp     al, 9
        je      .sk
        dec     si
        mov     dx, defname
        cmp     byte [si], 0Dh
        je      .create
        mov     dx, si
.nm:    lodsb
        cmp     al, ' '
        je      .end
        cmp     al, 0Dh
        jne     .nm
.end:   mov     byte [si-1], 0
.create:
        xor     cx, cx
        mov     ah, 3Ch
        int     21h
        jc      fileerr
        mov     [handle], ax
        mov     word [src], 0B000h
        mov     word [left], TOTAL / 64
.loop:  call    subget
        jc      subfail
        mov     bx, [handle]
        mov     cx, 64
        mov     dx, buf
        mov     ah, 40h
        int     21h
        jc      fileerr
        cmp     ax, 64
        jne     fileerr
        add     word [src], 64
        dec     word [left]
        jnz     .loop
        mov     bx, [handle]
        mov     ah, 3Eh
        int     21h
        mov     dx, okmsg
        mov     ah, 9
        int     21h
        mov     ax, 4C00h
        int     21h

fileerr:
        mov     dx, filemsg
        jmp     fail
subfail:
        mov     dx, submsg
fail:   mov     ah, 9
        int     21h
        mov     ax, 4C01h
        int     21h

waitbit:
        push    bx
        push    cx
        mov     dx, SUBCTL
        mov     bx, 64
.o:     mov     cx, 0FFFFh
.i:     in      al, dx
        and     al, 80h
        cmp     al, ah
        je      .ok
        loop    .i
        dec     bx
        jnz     .o
        stc
        jmp     short .r
.ok:    clc
.r:     pop     cx
        pop     bx
        ret

subget: cli
        push    si
        xor     ah, ah
        call    waitbit
        jc      .fail
        mov     dx, SUBCTL
        mov     al, 80h
        out     dx, al
        mov     ah, 80h
        call    waitbit
        jc      .rel
        mov     dx, SHRAM
        xor     al, al
        out     dx, al
        inc     dx
        out     dx, al
        inc     dx
        mov     si, cmdtab
        mov     cx, cmdlen
.c:     lodsb
        out     dx, al
        inc     dx
        loop    .c
        mov     dx, SHRAM + 12
        mov     ax, [src]
        xchg    al, ah
        out     dx, al
        inc     dx
        xchg    al, ah
        out     dx, al
        mov     dx, SUBCTL
        xor     al, al
        out     dx, al
        xor     ah, ah
        call    waitbit
        jc      .fail
        mov     dx, SUBCTL
        mov     al, 80h
        out     dx, al
        mov     ah, 80h
        call    waitbit
        jc      .rel
        mov     dx, CHUNK
        mov     di, buf
        mov     cx, 64
.r:     in      al, dx
        mov     [di], al
        inc     di
        inc     dx
        loop    .r
        mov     dx, SHRAM
        mov     al, 80h
        out     dx, al
        mov     dx, SHRAM + 2
        mov     al, 3
        out     dx, al
        inc     dx
        xor     al, al
        out     dx, al
        mov     dx, SUBCTL
        out     dx, al
        pop     si
        sti
        clc
        ret
.rel:   mov     dx, SUBCTL
        xor     al, al
        out     dx, al
.fail:  pop     si
        sti
        stc
        ret

cmdtab: db      3Fh, 'YAMAUCHI', 91h
        dw      0B000h
        db      9Fh, 0C0h, 0, 40h, 90h
cmdlen  equ     $ - cmdtab

defname db      'SUBSYS11.ROM', 0
okmsg   db      'Saved.', 0Dh, 0Ah, '$'
filemsg db      'File error.', 0Dh, 0Ah, '$'
submsg  db      'The sub CPU does not answer.', 0Dh, 0Ah, '$'
handle  dw      0
src     dw      0
left    dw      0
buf     times 64 db 0
