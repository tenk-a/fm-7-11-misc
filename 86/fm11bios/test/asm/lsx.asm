; LSX.COM - FindFirst/FindNext *.* and print every name in hex (the DOS file name bytes)
        bits 16
        cpu 8086
        org 100h
        mov dx, dta
        mov ah, 1Ah
        int 21h
        mov dx, spec
        xor cx, cx
        mov ah, 4Eh
        int 21h
.l:     jc .end
        mov si, dta + 1Eh
.b:     lodsb
        or al, al
        jz .nl
        call hex
        jmp .b
.nl:    mov dl, 13
        mov ah, 2
        int 21h
        mov dl, 10
        mov ah, 2
        int 21h
        mov ah, 4Fh
        int 21h
        jmp .l
.end:   ret
hex:    push ax
        mov cl, 4
        shr al, cl
        call nib
        pop ax
        and al, 0Fh
nib:    add al, '0'
        cmp al, '9'
        jbe .p
        add al, 7
.p:     mov dl, al
        mov ah, 2
        int 21h
        ret
spec:   db '*.*', 0
dta:    times 64 db 0
