; SDUMP.COM - read the sub CPU memory with YAMAUCHI MOVE (sub address -> shared RAM $9FA0) and classify it in 96 byte chunks
; usage: edit START and END (sub CPU addresses; not the I/O area $AFE0 and up).  Output: one line per chunk:
;   addr Z (all 00) / F (all FF) / M xx xx xx xx xx xx xx xx (mixed: the first 8 bytes) + the number of 00 bytes
        bits 16
        cpu 8086
        org 100h
START   equ 8FA0h
END     equ 9F80h
SUBCTL  equ 0FD05h
SHRAM   equ 0FC80h
        mov word [cur], START
.next:  mov ax, [cur]
        cmp byte [cnt], 0
        jne .nolab
        call nl
        mov ax, [cur]
        call pw
.nolab: mov ax, [cur]
        inc byte [cnt]
        and byte [cnt], 15
        cmp ax, END
        jae .done
        call readchunk
        jc .fail
        call classify
        add word [cur], 96
        jmp .next
.fail:  mov si, m_to
        call puts
.done:  mov ax, 0003h
        int 10h
        mov bx, [outp]
        mov byte [bx], '$'
        mov dx, outbuf
        mov ah, 9
        int 21h
        ret

; read 96 bytes at the sub address AX into buf: CF = time-out
readchunk:
        mov [src], ax
        call halt
        jc .e
        mov dx, SHRAM + 20h
        mov cx, 96
        mov al, 0AAh
.s:     out dx, al
        inc dx
        loop .s
        mov dx, SHRAM
        xor al, al
        out dx, al
        inc dx
        out dx, al
        inc dx
        mov al, 3Fh
        out dx, al
        inc dx
        mov cx, 8
        mov al, 'Y'
.p:     out dx, al
        inc dx
        loop .p
        mov al, 91h
        out dx, al
        inc dx
        mov ax, [src]
        xchg al, ah
        out dx, al
        inc dx
        xchg al, ah
        out dx, al
        inc dx
        mov al, 9Fh
        out dx, al
        inc dx
        mov al, 0A0h
        out dx, al
        inc dx
        xor al, al
        out dx, al
        inc dx
        mov al, 96
        out dx, al
        inc dx
        mov al, 90h
        out dx, al
        mov dx, SUBCTL
        xor al, al
        out dx, al
        mov bx, 60
.w:     xor cx, cx
.w2:    in al, dx
        test al, 80h
        jz .idle
        loop .w2
        dec bx
        jnz .w
        stc
        ret
.idle:  call halt
        jc .e
        mov di, buf
        mov dx, SHRAM + 20h
        mov cx, 96
.r:     in al, dx
        mov [di], al
        inc di
        inc dx
        loop .r
        mov dx, SHRAM
        mov al, 80h
        out dx, al
        mov dx, SHRAM + 2
        mov al, 3
        out dx, al
        inc dx
        xor al, al
        out dx, al
        mov dx, SUBCTL
        out dx, al
        clc
        ret
.e:     mov dx, SUBCTL
        xor al, al
        out dx, al
        stc
        ret

halt:   mov bx, 60
.a:     xor cx, cx
.b:     mov dx, SUBCTL
        in al, dx
        test al, 80h
        jz .go
        loop .b
        dec bx
        jnz .a
        stc
        ret
.go:    mov al, 80h
        out dx, al
        mov bx, 60
.c1:    xor cx, cx
.c2:    in al, dx
        test al, 80h
        jnz .ok
        loop .c2
        dec bx
        jnz .c1
        stc
        ret
.ok:    clc
        ret

classify:
        mov si, buf
        mov cx, 96
        xor bx, bx              ; BL = number of 00, BH = number of FF
.c:     lodsb
        or al, al
        jnz .nz
        inc bl
.nz:    cmp al, 0FFh
        jne .nf
        inc bh
.nf:    loop .c
        mov dl, 'Z'
        cmp bl, 96
        je .out
        mov dl, 'F'
        cmp bh, 96
        je .out
        mov dl, 'M'
.out:   call putc
        ret

putc:   push bx
        mov bx, [outp]
        mov [bx], dl
        inc word [outp]
        pop bx
        ret
puts:   lodsb
        or al, al
        jz .r
        mov dl, al
        call putc
        jmp puts
.r:     ret
nl:     mov dl, 13
        call putc
        mov dl, 10
        call putc
        ret
pw:     push ax
        mov al, ah
        call pb
        pop ax
        call pb
        mov dl, ' '
        call putc
        ret
pb:     push cx
        push ax
        mov cl, 4
        shr al, cl
        call pn
        pop ax
        and al, 0Fh
        call pn
        pop cx
        ret
pn:     add al, '0'
        cmp al, '9'
        jbe .o
        add al, 7
.o:     mov dl, al
        call putc
        ret
m_z:    db 'Z', 0
m_f:    db 'F', 0
m_to:   db 'time-out', 13, 10, 0
cur:    dw 0
cnt:    db 0
src:    dw 0
buf:    times 96 db 0
outp:   dw outbuf
outbuf: times 2400 db 0
