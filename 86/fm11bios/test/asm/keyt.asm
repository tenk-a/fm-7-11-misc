; KEYT.COM - a check of the FM-11 keyboard: the sum of the key module, then 10 s
; each: FD03:FD00FD01 with FD02h = 90h, 10h, the keys of INT 16h (AH:AL/route)
        bits 16
        cpu 8086
        org 100h
T       equ 182
        xor ax, ax
        mov es, ax
        mov si, ms
        call puts
        mov ax, [es:4F0h]
        push ax
        call hex4
        mov si, mk
        call puts
        pop ds
        mov si, 4400h
        mov cx, 1000
        xor bx, bx
        xor ax, ax
.c:     lodsb
        add bx, ax
        loop .c
        push cs
        pop ds
        mov ax, bx
        call hex4
        mov si, m90
        mov al, 90h
        call mon
        mov si, m10
        mov al, 10h
        call mon
        mov ax, 0F200h
        int 16h
        cmp al, 2
        jne .m
        mov al, 90h
        mov dx, 0FD02h
        out dx, al
.m:     mov si, m16
        call puts
        call t0set
.k:     mov ah, 1
        int 16h
        jz .n
        xor ah, ah
        int 16h
        push ax
        mov al, ah
        call hex
        mov al, ':'
        call put
        pop ax
        call hex
        mov al, '/'
        call put
        mov ax, 0F200h
        int 16h
        add al, '0'
        call put
        mov al, ' '
        call put
.n:     call tend
        jnc .k
        mov si, mt
        call puts
        mov ax, [es:46Ch]
        sub ax, [first]
        call hex4
        mov si, me
        call puts
        ret

mon:    mov dx, 0FD02h
        out dx, al
        call puts
        mov byte [force], 1
        call t0set
.l:     mov dx, 0FD03h
        in al, dx
        mov bl, al
        mov dl, 0
        in al, dx
        mov bh, al
        inc dx
        in al, dx
        mov cl, al
        cmp byte [force], 0
        jne .p
        cmp bx, [last]
        jne .p
        cmp cl, [last + 2]
        je .s
.p:     mov byte [force], 0
        mov [last], bx
        mov [last + 2], cl
        mov al, bl
        call hex
        mov al, ':'
        call put
        mov al, bh
        call hex
        mov al, cl
        call hex
        mov al, ' '
        call put
.s:     call tend
        jnc .l
        ret

t0set:  mov ax, [es:46Ch]
        mov [t0], ax
        cmp byte [seen], 0
        jne .r
        mov [first], ax
        mov byte [seen], 1
.r:     mov word [n], 0
        mov byte [n + 2], 0
        ret

tend:   mov ax, [es:46Ch]
        sub ax, [t0]
        cmp ax, T
        jae .e
        inc word [n]
        jnz .c
        inc byte [n + 2]
        cmp byte [n + 2], 8
        jae .e
.c:     clc
        ret
.e:     stc
        ret

puts:   lodsb
        or al, al
        jz .r
        call put
        jmp puts
.r:     ret
hex4:   push ax
        mov al, ah
        call hex
        pop ax
hex:    push ax
        push cx
        mov cl, 4
        shr al, cl
        pop cx
        call nib
        pop ax
        and al, 0Fh
nib:    add al, '0'
        cmp al, '9'
        jbe put
        add al, 7
put:    push bx
%ifdef ERRPUT
        push cx
        push dx
        mov [pc], al
        mov ah, 40h
        mov bx, 2
        mov cx, 1
        mov dx, pc
        int 21h
        pop dx
        pop cx
%else
        mov ah, 0Eh
        xor bx, bx
        int 10h
%endif
        pop bx
        ret
pc:     db 0
ms:     db 'shim ', 0
mk:     db ' KEYM ', 0
m90:    db 13, 10, 'FD02=90 FD03:FD00FD01 (press keys, 10 s): ', 0
m10:    db 13, 10, 'FD02=10 FD03:FD00FD01 (press keys, 10 s): ', 0
m16:    db 13, 10, 'INT 16h AH:AL/route (press keys, 10 s): ', 0
mt:     db 13, 10, 'ticks ', 0
me:     db 13, 10, 0
t0:     dw 0
first:  dw 0
seen:   db 0
n:      db 0, 0, 0
last:   db 0, 0, 0
force:  db 0
