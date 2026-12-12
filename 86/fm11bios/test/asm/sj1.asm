; SJ1.COM - Shift-JIS text and IBM line-drawing characters on the FM-11 through a sub CPU drawing engine (sj1.s09):
; the 8088 converts Shift-JIS -> JIS -> kanji ROM pattern number (FM-TechKnow ch. 11, checked on the screen) and sends drawing
; operations with the TEST command; the box is drawn with 8x16 bitmaps (the IBM line characters have no glyph in the FM-11 font).
        bits 16
        cpu 8086
        org 100h
SUBCTL  equ 0FD05h
SHRAM   equ 0FC80h
        mov dx, 0FDA0h
        mov al, 0Fh
        out dx, al              ; text and graphic display on
        mov ax, 0003h
        int 10h
        ; the engine into the sub CPU RAM: pieces of 96 bytes
        mov si, engine
        mov bp, 9400h
        mov bx, enginelen
.eng:   mov cx, 96
        cmp bx, cx
        jae .l
        mov cx, bx
.l:     push bx
        push cx
        push si
        mov di, si
        mov dx, cx
        call movecmd            ; MOVE the DX bytes at DI to the sub address BP
        pop si
        pop cx
        pop bx
        add si, cx
        add bp, cx
        sub bx, cx
        jnz .eng
        ; ASCII on the text screen (row 0)
        xor dx, dx
        mov ah, 02h
        xor bh, bh
        int 10h
        mov si, t_ascii
        call ptext
        mov byte [row], 2
        mov si, line1
        call sjis_line
        mov byte [row], 4
        mov si, line2
        call sjis_line
        mov byte [row], 6
        mov si, line3
        call sjis_line
        call box
        mov ah, 02h
        xor bh, bh
        mov dx, 1400h
        int 10h
        ret

ptext:  lodsb
        or al, al
        jz .r
        mov ah, 0Eh
        int 10h
        jmp ptext
.r:     ret

; draw the Shift-JIS string at SI from column 2 in row [row]: a double-byte character takes 2 cells, ASCII 1 cell (not drawn)
sjis_line:
        mov byte [col], 2
        mov di, ops
.next:  lodsb
        or al, al
        jz .end
        cmp al, 81h
        jb .ascii
        mov ah, al
        lodsb
        call sj2idx             ; AH = lead, AL = trail -> AX = pattern number
        mov bx, ax
        mov byte [di], 1
        mov al, [col]
        mov [di + 1], al
        mov al, [row]
        mov [di + 2], al
        mov [di + 3], bh
        mov [di + 4], bl
        add di, 5
        add byte [col], 2
        jmp short .chk
.ascii: add byte [col], 1
.chk:   mov ax, di
        sub ax, ops
        cmp ax, 80              ; 16 kanji per command at most
        jb .next
        call flushops
        jmp .next
.end:   call flushops
        ret

flushops:
        push si                 ; the transfer uses SI
        mov byte [di], 0
        inc di
        mov dx, di
        sub dx, ops             ; payload length
        mov di, ops
        call runops
        mov di, ops
        pop si
        ret

; AH = lead byte, AL = trail byte (Shift-JIS) -> AX = the kanji ROM pattern number
sj2idx: push bx
        push cx
        push dx
        push si
        mov bl, al              ; BL = s2
        mov bh, ah              ; BH = s1
        cmp bh, 0A0h
        jb .a
        sub bh, 0C1h
        jmp short .b
.a:     sub bh, 81h
.b:     shl bh, 1
        add bh, 21h             ; BH = JIS hi (first of the pair)
        cmp bl, 9Fh
        jb .c
        inc bh
        sub bl, 7Eh             ; BL = JIS lo
        jmp short .d
.c:     cmp bl, 80h
        jb .e
        sub bl, 20h
        jmp short .d
.e:     sub bl, 1Fh
.d:     xor cx, cx              ; CL = q = lo.5*16 + lo.6*8 + hi.4*4 + hi.5*2 + hi.6
        test bl, 20h
        jz .q1
        add cl, 16
.q1:    test bl, 40h
        jz .q2
        add cl, 8
.q2:    test bh, 10h
        jz .q3
        add cl, 4
.q3:    test bh, 20h
        jz .q4
        add cl, 2
.q4:    test bh, 40h
        jz .q5
        inc cl
.q5:    xor dx, dx              ; DL = the block (RA11..RA9)
        mov si, qtab
.f:     mov al, [si]
        cmp al, 0FFh
        je .m
        cmp al, cl
        je .hit
        add si, 2
        jmp .f
.hit:   mov dl, [si + 1]
.m:     mov ax, dx
        mov ch, cl              ; keep q
        mov cl, 9
        shl ax, cl              ; block << 9
        mov dl, bh
        and dl, 0Fh
        xor dh, dh
        mov cl, 5
        shl dx, cl              ; (hi & 0Fh) << 5
        or ax, dx
        mov dl, bl
        and dl, 1Fh
        xor dh, dh
        or ax, dx
        cmp ch, 26              ; (JC14,13,12,6,5) = (0,1,0,1,1): RA8 = 1
        jne .done
        or ax, 0100h
.done:  pop si
        pop dx
        pop cx
        pop bx
        ret

; the IBM single-line box, 12 x 4 cells at column 4, row 9
box:    mov di, ops
        mov byte [bcol], 0
        mov byte [brow], 0
.cell:  mov al, [brow]
        mov ah, [bcol]
        cmp al, 0
        je .top
        cmp al, 3
        je .bot
        cmp ah, 0
        je .vert
        cmp ah, 11
        je .vert
        jmp .skip
.top:   mov si, g_tl
        cmp ah, 0
        je .go
        mov si, g_tr
        cmp ah, 11
        je .go
        mov si, g_h
        jmp short .go
.bot:   mov si, g_bl
        cmp ah, 0
        je .go
        mov si, g_br
        cmp ah, 11
        je .go
        mov si, g_h
        jmp short .go
.vert:  mov si, g_v
.go:    mov byte [di], 4
        mov al, [bcol]
        add al, 4
        mov [di + 1], al
        mov al, [brow]
        add al, 9
        mov [di + 2], al
        add di, 3
        mov cx, 16
.cp:    mov al, [si]
        mov [di], al
        inc si
        inc di
        loop .cp
        mov ax, di
        sub ax, ops
        cmp ax, 76
        jb .skip
        call flushops
.skip:  inc byte [bcol]
        cmp byte [bcol], 12
        jb .cell
        mov byte [bcol], 0
        inc byte [brow]
        cmp byte [brow], 4
        jb .cell
        call flushops
        ret

; --- sub CPU transfers ---
; MOVE the DX bytes at DI to the sub address BP
movecmd:
        mov ax, bp
        mov [cmdm + 12], ah
        mov [cmdm + 13], al
        mov byte [cmdm + 14], 0
        mov [cmdm + 15], dl
        mov si, cmdm
        mov cx, 17
        jmp tx
; run the drawing engine on the DX bytes of operations at DI
runops: mov si, cmdj
        mov cx, 13
        jmp tx
; send a TEST command: SI = command bytes (from +2), CX = length; DI = payload (to the shared RAM +20h), DX = payload length
tx:     push dx
        push cx
        push si
        push di
        call halt
        pop di
        pop si
        pop cx
        pop dx
        jc .e
        push cx
        mov cx, dx
        jcxz .nop
        mov bx, SHRAM + 20h
.pl:    mov al, [di]
        inc di
        push dx
        mov dx, bx
        out dx, al
        pop dx
        inc bx
        loop .pl
.nop:   pop cx
        mov dx, SHRAM
        xor al, al
        out dx, al
        inc dx
        out dx, al
        inc dx
.c:     lodsb
        out dx, al
        inc dx
        loop .c
        mov dx, SUBCTL
        xor al, al
        out dx, al
        mov bx, 60
.w:     xor cx, cx
.w2:    in al, dx
        test al, 80h
        jz .ok
        loop .w2
        dec bx
        jnz .w
.ok:    ret
.e:     mov dx, SUBCTL
        xor al, al
        out dx, al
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

; --- data ---
cmdm:   db 3Fh, 'YAMAUCHI', 91h, 9Fh, 0A0h, 0, 0, 0, 0, 90h
cmdj:   db 3Fh, 'YAMAUCHI', 93h, 94h, 00h, 90h
; q = (lo.5, lo.6, hi.4, hi.5, hi.6) -> the block RA11..RA9 (FM-TechKnow, list 11-1)
qtab:   db 18, 0, 10, 1, 26, 0, 22, 2, 14, 3, 30, 4, 17, 5, 9, 6, 25, 7, 0FFh
; the IBM line characters as 8x16 bitmaps (a single line through the middle: columns 3-4, rasters 7-8)
g_h:    db 0,0,0,0,0,0,0,0FFh,0FFh,0,0,0,0,0,0,0
g_v:    times 16 db 18h
g_tl:   db 0,0,0,0,0,0,0,1Fh,1Fh,18h,18h,18h,18h,18h,18h,18h
g_tr:   db 0,0,0,0,0,0,0,0F8h,0F8h,18h,18h,18h,18h,18h,18h,18h
g_bl:   db 18h,18h,18h,18h,18h,18h,18h,1Fh,1Fh,0,0,0,0,0,0,0
g_br:   db 18h,18h,18h,18h,18h,18h,18h,0F8h,0F8h,0,0,0,0,0,0,0
t_ascii: db 'ASCII = the text layer. Kanji = the kanji ROM drawn by a 6809 routine in the sub CPU. Box = bitmaps.', 0
line1:   db 93h, 0FAh, 96h, 7Bh, 8Ch, 0EAh, 82h, 0CCh, 95h, 5Ch, 8Eh, 0A6h, 83h, 65h, 83h, 58h, 83h, 67h, 0
line2:   db 8Ah, 0BFh, 8Eh, 9Ah, 82h, 71h, 82h, 6Eh, 82h, 6Ch, 82h, 0A9h, 82h, 0E7h, 8Eh, 9Ah, 8Ch, 60h, 82h, 0F0h, 93h, 0C7h, 82h, 0DDh, 8Dh, 9Eh, 82h, 0DDh, 81h, 41h, 83h, 54h, 83h, 75h, 82h, 62h, 82h, 6Fh, 82h, 74h, 91h, 0A4h, 82h, 0C5h, 95h, 60h, 89h, 0E6h, 82h, 0B5h, 82h, 0DCh, 82h, 0B7h, 81h, 42h, 0
line3:   db 82h, 0D0h, 82h, 0E7h, 82h, 0AAh, 82h, 0C8h, 81h, 40h, 83h, 4Ah, 83h, 5Eh, 83h, 4Ah, 83h, 69h, 81h, 40h, 91h, 53h, 8Ah, 70h, 82h, 60h, 82h, 61h, 82h, 62h, 82h, 50h, 82h, 51h, 82h, 52h, 81h, 40h, 81h, 49h, 81h, 48h, 81h, 9Ah, 81h, 9Bh, 81h, 0A2h, 0
row:    db 0
col:    db 0
brow:   db 0
bcol:   db 0
ops:    times 100 db 0
engine: incbin "sj1.bin"
enginelen equ $ - engine
