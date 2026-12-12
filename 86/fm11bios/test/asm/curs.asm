; CURS.COM - INT 10h AH=01h (the cursor shape) and the CRTC of the sub CPU: R10/R11 read back with a TEST command (MOVE 0Ah -> $AFEE, MOVE $AFEF -> the
; shared RAM, the same for 0Bh) as they are at the start, then after AH=01h with CX = 2000h (off), 0607h, 000Fh, and the CX of AH=03h.  Prints lines
; "CX=xxxx AH=03h CX=xxxx R10=xx R11=xx".
; R10 bits 5-6: 00 steady, 01 no cursor, 10/11 blinking; bits 0-4 the first raster; R11 the last raster.
        bits 16
        cpu 8086
        org 100h
SUBCTL  equ 0FD05h
SHRAM   equ 0FC80h
        mov si, m_start
        call puts
        call show
        mov si, cxs
.l:     lodsw
        or ax, ax
        jz .e
        push si
        mov cx, ax
        mov [cxv], ax
        mov ah, 1
        int 10h
        mov si, m_cx
        call puts
        mov ax, [cxv]
        call pw
        mov ah, 3                       ; AH=03h: CX = the shape back
        xor bh, bh
        int 10h
        mov [cxv], cx
        mov si, m_get
        call puts
        mov ax, [cxv]
        call pw
        call show
        pop si
        jmp .l
.e:     mov cx, 0607h
        mov ah, 1
        int 10h
        ret

; read R10, R11 and print them
show:   call halt
        jc .to
        mov si, blk
        mov dx, SHRAM
        mov cx, blklen
.w:     lodsb
        out dx, al
        inc dx
        loop .w
        mov dx, SUBCTL
        xor al, al
        out dx, al
        call halt                       ; (waits until the command is done)
        jc .to
        mov dx, SHRAM + 38h
        in al, dx
        mov [v10], al
        inc dx
        in al, dx
        mov [v11], al
        mov dx, SHRAM                   ; the shared RAM: an empty PUT, then let the sub CPU go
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
        mov si, m_r10
        call puts
        mov al, [v10]
        call pb
        mov si, m_r11
        call puts
        mov al, [v11]
        call pb
        mov si, m_nl
        jmp puts
.to:    mov dx, SUBCTL
        xor al, al
        out dx, al
        mov si, m_to
        jmp puts

halt:   mov bx, 60                      ; wait until the sub CPU is idle, then halt it; CF = no answer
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
.c:     xor cx, cx
.d:     in al, dx
        test al, 80h
        jnz .ok
        loop .d
        dec bx
        jnz .c
        stc
        ret
.ok:    clc
        ret

puts:   lodsb                           ; SI = a string ending with 0, through INT 21h AH=02h
        or al, al
        jz .r
        mov dl, al
        mov ah, 2
        int 21h
        jmp puts
.r:     ret
pw:     push ax
        mov al, ah
        call pb
        pop ax
pb:     push ax
        mov cl, 4
        shr al, cl
        call pn
        pop ax
        and al, 0Fh
pn:     add al, '0'
        cmp al, '9'
        jbe .p
        add al, 7
.p:     mov dl, al
        mov ah, 2
        int 21h
        ret

; the shared RAM from +0: 0, 0, TEST, 8 padding, MOVE +30h -> $AFEE (1), MOVE $AFEF -> +38h (1), MOVE +31h -> $AFEE (1), MOVE $AFEF -> +39h (1), END,
; zeros up to +30h, then 0Ah, 0Bh
blk:    db 0, 0, 3Fh, 'YYYYYYYY'
        db 91h, 9Fh, 0B0h, 0AFh, 0EEh, 0, 1
        db 91h, 0AFh, 0EFh, 9Fh, 0B8h, 0, 1
        db 91h, 9Fh, 0B1h, 0AFh, 0EEh, 0, 1
        db 91h, 0AFh, 0EFh, 9Fh, 0B9h, 0, 1
        db 90h
        times 30h - ($ - blk) db 0
        db 0Ah, 0Bh
blklen  equ $ - blk
cxs:    dw 2000h, 0607h, 000Fh, 0
cxv:    dw 0
v10:    db 0
v11:    db 0
m_start: db 'start   ', 0
m_cx:   db 'CX=', 0
m_get:  db ' AH=03h CX=', 0
m_r10:  db ' R10=', 0
m_r11:  db ' R11=', 0
m_nl:   db 13, 10, 0
m_to:   db ' no answer', 13, 10, 0
