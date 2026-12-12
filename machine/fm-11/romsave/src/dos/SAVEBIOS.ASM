; SAVEBIOS - save the 8088 BIOS ROM to a file (MS-DOS .COM)

        org     100h

start:  mov     si, 81h
        call    skipbl
        mov     dx, defname
        cmp     byte [si], 0Dh
        je      .create
        mov     dx, si
.nm:    lodsb
        cmp     al, ' '
        je      .end
        cmp     al, 0Dh
        jne     .nm
        dec     si
        mov     byte [si], 0
        jmp     short .size
.end:   mov     byte [si-1], 0
.size:  call    skipbl
        xor     bx, bx
.dg:    lodsb
        sub     al, '0'
        cmp     al, 9
        ja      .dgend
        mov     ah, 0
        xchg    ax, bx
        mov     cx, 10
        mul     cx
        add     bx, ax
        jmp     short .dg
.dgend: or      bx, bx
        jz      .create
        cmp     bx, 64
        ja      usage
        mov     [kb], bx
.create:
        xor     cx, cx
        mov     ah, 3Ch
        int     21h
        jc      fileerr
        mov     [handle], ax
        mov     cx, [kb]
        mov     ax, cx
        mov     bx, 1024
        mul     bx
        mov     bx, ax
        xor     ax, ax
        sub     ax, bx
        mov     [off], ax
.loop:  mov     bx, [handle]
        mov     cx, 1024
        mov     dx, [off]
        push    ds
        mov     ax, 0F000h
        mov     ds, ax
        mov     ah, 40h
        int     21h
        pop     ds
        jc      fileerr
        cmp     ax, 1024
        jne     fileerr
        add     word [off], 1024
        dec     word [kb]
        jnz     .loop
        mov     bx, [handle]
        mov     ah, 3Eh
        int     21h
        mov     dx, okmsg
        mov     ah, 9
        int     21h
        mov     ax, 4C00h
        int     21h

skipbl: lodsb
        cmp     al, ' '
        je      skipbl
        cmp     al, 9
        je      skipbl
        dec     si
        ret

usage:  mov     dx, usemsg
        jmp     short fail
fileerr:
        mov     dx, filemsg
fail:   mov     ah, 9
        int     21h
        mov     ax, 4C01h
        int     21h

defname db      'BIOS86.ROM', 0
okmsg   db      'Saved.', 0Dh, 0Ah, '$'
filemsg db      'File error.', 0Dh, 0Ah, '$'
usemsg  db      'Use: SAVEBIOS [file [kb 1-64]]', 0Dh, 0Ah, '$'
handle  dw      0
off     dw      0
kb      dw      4
