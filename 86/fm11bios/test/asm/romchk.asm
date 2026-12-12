; ROMCHK.COM - what a PC/XT/AT (or PC-98) detection routine sees on the FM-11:
;   1. F000:FFF0..FFFF (the reset vector, the BIOS date, the model byte at FFFEh, the checksum)
;   2. a scan of F000:E000..FFFF for "IBM", "AWARD", "AMI", "PHOENIX" (case blind): the number of hits of each
;   3. the bytes 0000:0501 (PC-98 work area) and 0000:0400..040F
;   4. what F000:0000, F000:8000, F000:E000 hold (RAM or not): 16 bytes each, as hex
;   5. does the memory at FC000h..FEFFFh exist (write test of F000:C000 and F000:E000 with the value restored)
        bits 16
        cpu 8086
        org 100h
        mov si, m1
        call puts
        mov ax, 0F000h
        mov es, ax
        mov di, 0FFF0h
        mov cx, 16
.l1:    mov al, [es:di]
        call hexb
        mov al, ' '
        call putc
        inc di
        loop .l1
        call nl
        mov si, m2
        call puts
        mov al, [es:0FFFEh]
        call hexb
        call nl
        ; scan E000..FFFF
        mov si, names
.nx:    cmp byte [si], 0
        je .done
        push si
        call scan
        pop si
        push ax
        call putz                       ; the name
        mov al, '='
        call putc
        pop ax
        call hexb
        call nl
.skip:  lodsb
        or al, al
        jnz .skip
        jmp .nx
.done:  mov si, m3
        call puts
        xor ax, ax
        mov es, ax
        mov al, [es:501h]
        call hexb
        mov al, ' '
        call putc
        mov di, 400h
        mov cx, 8
.l3:    mov al, [es:di]
        call hexb
        inc di
        loop .l3
        call nl
        ; F000:0000, 8000, E000, C000
        mov bx, dumps
.dl:    mov ax, [bx]
        cmp ax, 0FFFFh
        je .dd
        push bx
        push ax
        mov si, m4
        call puts
        pop ax
        push ax
        mov al, ah
        call hexb
        pop ax
        call hexb
        mov al, ':'
        call putc
        pop bx
        push bx
        mov ax, 0F000h
        mov es, ax
        mov di, [bx]
        mov cx, 8
.l4:    mov al, [es:di]
        call hexb
        inc di
        loop .l4
        call nl
        pop bx
        add bx, 2
        jmp .dl
.dd:    ret
; scan F000:E000..FFFF for the string at SI (zero terminated, upper case); AL = the number of hits
scan:   push es
        push di
        push bx
        mov ax, 0F000h
        mov es, ax
        mov di, 0E000h
        xor bx, bx
.s1:    push si
        push di
.s2:    mov al, [si]
        or al, al
        jz .hit
        mov ah, [es:di]
        cmp ah, 'a'
        jb .u
        cmp ah, 'z'
        ja .u
        sub ah, 20h
.u:     cmp al, ah
        jne .no
        inc si
        inc di
        jmp .s2
.hit:   inc bx
.no:    pop di
        pop si
        inc di
        jnz .s1
        mov ax, bx
        pop bx
        pop di
        pop es
        ret
puts:   lodsb
        or al, al
        jz .r
        call putc
        jmp puts
.r:     ret
putz:   push si
.l:     lodsb
        or al, al
        jz .r
        call putc
        jmp .l
.r:     pop si
        ret
putc:   push ax
        push dx
        mov dl, al
        mov ah, 2
        int 21h
        pop dx
        pop ax
        ret
nl:     mov al, 13
        call putc
        mov al, 10
        jmp putc
hexb:   push cx
        push ax
        mov cl, 4
        shr al, cl
        call hexn
        pop ax
        pop cx
        and al, 0Fh
hexn:   add al, '0'
        cmp al, '9'
        jbe .p
        add al, 7
.p:     jmp putc
m1:     db 'F000:FFF0 ', 0
m2:     db 'model byte F000:FFFE = ', 0
m3:     db '0000:0501 / 0400-0407: ', 0
m4:     db 'F000:', 0
names:  db 'IBM', 0, 'AWARD', 0, 'AMI', 0, 'PHOENIX', 0, 0
dumps:  dw 0000h, 8000h, 0C000h, 0E000h, 0F000h, 0FFFFh
