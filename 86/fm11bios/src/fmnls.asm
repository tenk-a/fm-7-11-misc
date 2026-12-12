; FMNLS.SYS - NLSFUNC stand-in (DEVICE=FMNLS.SYS): CHCP sets the FM11MODE text mode
        bits 16
        cpu 8086
        org 0

        dd -1
        dw 8000h
        dw strategy
        dw interrupt
        db 'FMNLS_CP'

rqh:    dd 0
old2f:  dd 0
old21:  dd 0
dbp:    dd 0                            ; the DBCS lead byte table of the DOS (behind its length word)

strategy:
        mov [cs:rqh], bx
        mov [cs:rqh + 2], es
        retf

interrupt:
        push ax
        push bx
        push es
        les bx, [cs:rqh]
        cmp byte [es:bx + 2], 0
        je init
        mov word [es:bx + 3], 8103h     ; no other request
.r:     pop es
        pop bx
        pop ax
        retf

h2f:    cmp ah, 14h
        jne .ch
        cmp al, 0
        jne .n0
        mov al, 0FFh                    ; NLSFUNC is installed
        iret
.n0:    cmp al, 1
        jne .ch
        cmp bx, 932
        je .j
        cmp bx, 437
        je .i
        mov al, 1                       ; refused
        jmp short .err
.j:     mov al, 3
        jmp short .set
.i:     mov al, 1
.set:   call setm
        xor al, al
        push bp
        mov bp, sp
        and word [bp + 6], 0FFFEh       ; CF = 0 (the flags of the caller)
        pop bp
        iret
.err:   push bp
        mov bp, sp
        or word [bp + 6], 1             ; CF = 1
        pop bp
        iret
.ch:    jmp far [cs:old2f]

; AL = 3 (AX) or 1 (437): the text mode
setm:   push dx
        push ax
        mov ah, 0F4h
        int 10h
        and al, 1Ch                     ; the DOS/V, FM and BS bits of the mode stay
        mov dl, al
        pop ax
        or al, dl
        pop dx
        push ax
        mov ah, 0F3h
        int 10h
        pop ax

; the DOS lead byte table follows the mode: 81h-9Fh, E0h-FCh with Shift-JIS (bit 1 of AL), else empty
dbcs:   push ax
        push bx
        push si
        push ds
        lds si, [cs:dbp]
        mov bx, 6
        test al, 2
        jnz .on
        xor bx, bx
.on:    mov [si - 2], bx
        mov word [si], 0
        mov word [si + 2], 0
        mov word [si + 4], 0
        test al, 2
        jz .d
        mov word [si], 9F81h
        mov word [si + 2], 0FCE0h
.d:     pop ds
        pop si
        pop bx
        pop ax
        ret

h21:    cmp ax, 6602h                   ; EDR-DOS sets the code page in the kernel, without INT 2Fh AH=14h
        jne .g
        cmp bx, 932
        je .j
        cmp bx, 437
        jne .c
        mov al, 1
        jmp short .m
.j:     mov al, 3
.m:     call setm
        mov al, 2
        clc
        jmp short .r
.g:     cmp ax, 6601h
        jne .c
        pushf
        call far [cs:old21]
        jc .r
        push ax
        mov ah, 0F4h
        int 10h
        mov bx, 932                     ; the code page follows the text mode: 932 with Shift-JIS (AX, DOSV), else 437
        test al, 2
        jnz .p
        mov bx, 437
.p:     pop ax
.r:     sti
        retf 2
.c:     jmp far [cs:old21]

resident_end:

init:   push cx
        push dx
        push si
        push di
        push ds
        mov ax, 6300h
        int 21h                         ; DS:SI = the DBCS table of the DOS
        mov [cs:dbp], si
        mov [cs:dbp + 2], ds
        push cs
        pop ds
        mov ah, 0F4h
        int 10h
        call dbcs                     ; the table of the DOS follows the mode now
        xor ax, ax
        mov es, ax
        cli
        mov ax, [es:2Fh * 4]
        mov [old2f], ax
        mov ax, [es:2Fh * 4 + 2]
        mov [old2f + 2], ax
        mov word [es:2Fh * 4], h2f
        mov [es:2Fh * 4 + 2], cs
        mov ax, [es:21h * 4]
        mov [old21], ax
        mov ax, [es:21h * 4 + 2]
        mov [old21 + 2], ax
        mov word [es:21h * 4], h21
        mov [es:21h * 4 + 2], cs
        sti
        mov dx, msg
        mov ah, 9
        int 21h
        les bx, [rqh]
        mov word [es:bx + 0Eh], resident_end
        mov [es:bx + 10h], cs
        mov word [es:bx + 3], 0100h
        pop ds
        pop di
        pop si
        pop dx
        pop cx
        jmp interrupt.r
msg:    db 'FMNLS: CHCP 932 / 437', 13, 10, '$'
