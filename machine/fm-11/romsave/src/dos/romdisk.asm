; ROMDISK - boot disk program that saves the BIOS ROM and the sub ROM

        bits    16
        org     0

%ifndef SUB_LBA
%define SUB_LBA 21
%endif
%ifndef BIOS_LBA
%define BIOS_LBA 101
%endif
STAGE2    equ   200h
STACKTOP  equ   0F000h
SECBUF    equ   1000h

FCMD    equ     0FD30h
FTRK    equ     0FD31h
FSEC    equ     0FD32h
FDAT    equ     0FD33h
FSID    equ     0FD34h
FDRV    equ     0FD35h
SUBCTL  equ     0FD05h
SHRAM   equ     0FC80h
CHUNK   equ     0FCC0h

boot:   jmp     short code
        nop
        times   3Eh - ($ - $$) db 0
code:   cli
        mov     ax, cs
        mov     ds, ax
        mov     es, ax
        mov     ss, ax
        mov     sp, STACKTOP
        cld
        xor     al, al
        mov     dx, 0FD02h
        out     dx, al
        mov     al, 0Ah
        call    fcmd
        mov     di, STAGE2
        mov     cl, 5
.rd:    call    rd128
        jnz     .fail
        inc     cl
        cmp     cl, 27
        jb      .rd
        jmp     stage2
.fail:  mov     al, 'R'
        mov     dx, 0FC81h
        out     dx, al
.h:     hlt
        jmp     .h

rd128:  push    di
        mov     bx, cs
        shl     bx, 4
        add     bx, di
        xor     ch, ch
        mov     al, 45h
        push    cx
        mov     cl, 127
        call    dmaprog
        pop     cx
        mov     dx, FSID
        xor     al, al
        out     dx, al
        mov     dx, FSEC
        mov     al, cl
        out     dx, al
        mov     al, 80h
        call    fcmd
        and     al, 0DCh
        pop     di
        lea     di, [di + 128]
        ret

dmaprog:
        push    ax
        mov     dx, 1Ch
        out     dx, al
        mov     dx, 12h
        mov     al, bl
        out     dx, al
        mov     al, bh
        out     dx, al
        mov     dx, 13h
        mov     al, cl
        out     dx, al
        xor     al, al
        out     dx, al
        mov     dx, 21h
        mov     al, ch
        out     dx, al
        pop     ax
        mov     dx, 1Bh
        out     dx, al
        mov     dx, 1Ah
        mov     al, 1
        out     dx, al
        ret
fcmd:   push    cx
        push    dx
        mov     dx, FCMD
        out     dx, al
        mov     dx, FCMD + 7
        mov     ah, 12
        xor     cx, cx
.l:     in      al, dx
        test    al, 40h
        jnz     .d
        loop    .l
        dec     ah
        jnz     .l
        mov     dx, FCMD
        mov     al, 0D0h
        out     dx, al
        mov     al, 80h
        jmp     short .e
.d:     mov     dx, FCMD
        in      al, dx
.e:     pop     dx
        pop     cx
        ret

        times   1FEh - ($ - $$) db 0
        dw      0AA55h

stage2: mov     si, cmd_erase
        mov     cx, 3
        call    subcmd
        mov     si, m_title
        call    puts
        mov     si, m_bios
        call    puts
        mov     ax, BIOS_LBA
        mov     bx, 0F000h
        mov     cx, 16
.b:     push    cx
        push    ax
        push    ds
        mov     si, bx
        mov     cx, 0F000h
        mov     ds, cx
        call    wrlba
        pop     ds
        pop     ax
        pop     cx
        jc      wrfail
        inc     ax
        add     bx, 256
        loop    .b
        mov     si, m_sub
        call    puts
        mov     word [src], 0B000h
        mov     word [lba], SUB_LBA
        mov     word [left], 80
.s:     mov     di, SECBUF
        mov     cx, 4
.c:     push    cx
        push    di
        call    subget
        pop     di
        pop     cx
        jc      subfail
        add     di, 64
        add     word [src], 64
        loop    .c
        mov     ax, [lba]
        mov     si, SECBUF
        call    wrlba
        jc      wrfail
        inc     word [lba]
        dec     word [left]
        jnz     .s
        mov     si, m_done
        call    puts
stop:   hlt
        jmp     stop

wrfail: mov     si, m_wr
        jmp     short fail
subfail:
        mov     si, m_sub_fail
fail:   call    puts
        jmp     stop

wrlba:  mov     byte [cs:wtry], 5
.t:     push    ax
        push    si
        call    wrlba1
        pop     si
        pop     ax
        jnc     .ok
        dec     byte [cs:wtry]
        jz      .bad
        push    ax
        mov     al, 0Ah
        call    fcmd
        pop     ax
        jmp     .t
.ok:    clc
        ret
.bad:   stc
        ret

wrlba1: push    bx
        push    cx
        push    dx
        xor     dx, dx
        mov     bx, 26
        div     bx
        inc     dx
        mov     cl, dl
        inc     ax
        mov     bl, al
        and     bl, 1
        or      bl, 40h
        shr     ax, 1
        mov     bh, al
        mov     dx, FSID
        mov     al, bl
        out     dx, al
        mov     dx, FSEC
        mov     al, cl
        out     dx, al
        mov     dx, FTRK
        in      al, dx
        cmp     al, bh
        je      .on
        mov     dx, FDAT
        mov     al, bh
        out     dx, al
        mov     al, 1Ah
        call    fcmd
.on:    mov     ax, ds
        mov     dx, ax
        shl     ax, 4
        shr     dx, 12
        add     ax, si
        adc     dx, 0
        mov     bx, ax
        mov     ch, dl
        mov     cl, 255
        mov     al, 49h
        call    dmaprog
        mov     al, 0A0h
        call    fcmd
        and     al, 0DCh
        jnz     .err
        clc
        jmp     short .out
.err:   stc
.out:   pop     dx
        pop     cx
        pop     bx
        ret

subcmd: push    ax
        push    dx
        mov     dx, SUBCTL
.w1:    in      al, dx
        test    al, 80h
        jnz     .w1
        mov     al, 82h
        out     dx, al
.w2:    in      al, dx
        test    al, 80h
        jz      .w2
        mov     dx, SHRAM
        xor     al, al
        out     dx, al
        inc     dx
        out     dx, al
        inc     dx
.c:     lodsb
        out     dx, al
        inc     dx
        loop    .c
        mov     dx, SUBCTL
        mov     al, 2
        out     dx, al
        pop     dx
        pop     ax
        ret

puts:   push    cx
        push    di
        mov     di, SECBUF + 512
        mov     cl, [si]
        xor     ch, ch
        mov     byte [di], 3
        mov     [di + 1], cl
        push    cx
        inc     si
        add     di, 2
        rep     movsb
        pop     cx
        add     cx, 2
        mov     si, SECBUF + 512
        call    subcmd
        pop     di
        pop     cx
        ret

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

subget: push    si
        xor     ah, ah
        call    waitbit
        jc      .fail
        mov     dx, SUBCTL
        mov     al, 82h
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
        mov     al, 2
        out     dx, al
        xor     ah, ah
        call    waitbit
        jc      .fail
        mov     dx, SUBCTL
        mov     al, 82h
        out     dx, al
        mov     ah, 80h
        call    waitbit
        jc      .rel
        mov     dx, CHUNK
        mov     cx, 64
.r:     in      al, dx
        stosb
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
        mov     al, 2
        out     dx, al
        pop     si
        clc
        ret
.rel:   mov     dx, SUBCTL
        mov     al, 2
        out     dx, al
.fail:  pop     si
        stc
        ret

cmd_erase: db   02h, 0, 7
cmdtab: db      3Fh, 'YAMAUCHI', 91h
        dw      0B000h
        db      9Fh, 0C0h, 0, 40h, 90h
cmdlen  equ     $ - cmdtab

m_title: db     m_title_e - m_title - 1
        db      'FM-11 ROM SAVER', 0Dh, 0Ah
m_title_e:
m_bios: db      m_bios_e - m_bios - 1
        db      'SAVING BIOS86.ROM', 0Dh, 0Ah
m_bios_e:
m_sub:  db      m_sub_e - m_sub - 1
        db      'SAVING SUBSYS11.ROM (1-2 MINUTES)', 0Dh, 0Ah
m_sub_e:
m_done: db      m_done_e - m_done - 1
        db      'DONE. TURN OFF THE POWER.', 0Dh, 0Ah
m_done_e:
m_wr:   db      m_wr_e - m_wr - 1
        db      'DISK WRITE ERROR.', 0Dh, 0Ah
m_wr_e:
m_sub_fail: db  m_sub_fail_e - m_sub_fail - 1
        db      'THE SUB CPU DOES NOT ANSWER.', 0Dh, 0Ah
m_sub_fail_e:

wtry    db      0
src     dw      0
lba     dw      0
left    dw      0
