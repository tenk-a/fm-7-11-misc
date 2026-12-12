; TM.COM - "TM command": runs A:\COMMAND.COM /C command, waits 6 ticks for the screen, appends "command = ticks" (decimal, the 6 taken off)
; to A:\RES.TXT.  "TM -command": the same with 0040:00F4h set while the command runs (the clock tick leaves the screen alone)
        bits 16
        cpu 8086
        org 100h
        mov sp, stk
        mov bx, (stk - $$ + 100h + 15) / 16
        mov ah, 4Ah
        int 21h
        mov si, 81h
.sk:    cmp byte [si], ' '
        jne .cp
        inc si
        jmp .sk
.cp:    mov di, tail + 4
        mov [name], si
        cmp byte [si], '-'
        jne .n
        inc si
        inc byte [quiet]
.n:     xor cx, cx
.c:     lodsb
        cmp al, 13
        je .ce
        stosb
        inc cx
        jmp .c
.ce:    mov [nlen], cx
        mov byte [di], 13
        add cl, 3
        mov [tail], cl
        mov [pb + 4], cs
        mov [pb + 8], cs
        mov [pb + 12], cs
        mov al, [quiet]
        call setf4
        call tick
        mov [t0], ax
        mov [ssv], sp
        mov dx, comspec
        mov bx, pb
        mov ax, 4B00h
        int 21h
        cli
        mov ax, cs
        mov ds, ax
        mov es, ax
        mov ss, ax
        mov sp, [ssv]
        sti
        cld
        xor al, al
        call setf4
        mov cx, 6
.w:     call tick
        mov bx, ax
.w2:    call tick
        cmp ax, bx
        je .w2
        loop .w
        sub ax, [t0]
        sub ax, 6
        mov di, tail + 4
        add di, [nlen]
        cmp byte [quiet], 0
        je .q
        mov byte [di], '-'
        inc di
.q:     mov word [di], ' ='
        mov byte [di + 2], ' '
        add di, 3
        mov bx, 10000
        call digit
        mov bx, 1000
        call digit
        mov bx, 100
        call digit
        mov bx, 10
        call digit
        add al, '0'
        stosb
        mov ax, 0A0Dh
        stosw
        mov [nlen], di
        mov dx, resname
        mov ax, 3D02h
        int 21h
        jnc .op
        mov dx, resname
        xor cx, cx
        mov ah, 3Ch
        int 21h
        jc .x
.op:    mov bx, ax
        xor cx, cx
        xor dx, dx
        mov ax, 4202h
        int 21h
        mov dx, tail + 4
        mov cx, [nlen]
        sub cx, dx
        mov ah, 40h
        int 21h
        mov ah, 3Eh
        int 21h
.x:     mov ax, 4C00h
        int 21h
digit:  xor dx, dx
        div bx
        add al, '0'
        stosb
        mov ax, dx
        ret
tick:   push ds
        mov ax, 40h
        mov ds, ax
        mov ax, [6Ch]
        pop ds
        ret
setf4:  push ds
        mov bx, 40h
        mov ds, bx
        mov [0F4h], al
        pop ds
        ret
comspec: db 'A:\COMMAND.COM', 0
resname: db 'A:\RES.TXT', 0
quiet:  db 0
name:   dw 0
t0:     dw 0
ssv:    dw 0
nlen:   dw 0
pb:     dw 0, tail, 0, 5Ch, 0, 6Ch, 0
tail:   db 0, ' /C '
        times 140 db 0
        times 256 db 0
stk:
