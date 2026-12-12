; DOSV.COM - the DOS/V calls: INT 10h AH=0FEh (VRAM address), AH=0FFh (update), AX=0073h (mode), AX=1130h (font info).
; page 1: mode 73h, FEh result, rows written + FFh;  (key)  page 2: a row written WITHOUT FFh (must show up within a second);  (key)  page 3: FFh with one cell
        bits 16
        cpu 8086
        org 100h
        mov dx, 0FDA0h
        mov al, 0Fh
        out dx, al
        mov ax, 0073h
        int 10h                         ; the J text mode of DOS/V = our 80x25
        mov ah, 0Fh
        int 10h
        mov [mode_ret], al
        xor di, di
        mov ah, 0FEh
        int 10h                         ; ES = the text VRAM segment (B800h, BC00h in the DOS/V mode), DI = 0
        mov ax, es
        mov [fe_seg], ax
        mov [vseg], ax
        mov ax, 1130h
        mov bh, 6
        int 10h
        mov [cx_ret], cx
        mov [dl_ret], dl
        mov es, [vseg]
        mov di, 160 * 1
        mov si, t1
        call put
        mov di, 160 * 1
        mov cx, 60
        mov ah, 0FFh
        int 10h
        mov di, 160 * 3
        mov si, t2
        call put
        mov di, 160 * 3
        mov cx, 40
        mov ah, 0FFh
        int 10h
        call key
        ; page 2: no update call
        mov es, [vseg]
        mov di, 160 * 6
        mov si, t3
        call put
        call key
        ; page 3: a single cell, and the BIOS teletype (it must write the same screen)
        mov di, 160 * 10
        mov ah, 02h
        xor bh, bh
        mov dx, 0A00h
        int 10h
        mov si, t4
.tt:    lodsb
        or al, al
        jz .tte
        mov ah, 0Eh
        int 10h
        jmp .tt
.tte:   mov es, [vseg]
        mov di, 160 * 8 + 4
        mov word [es:di], 0E40h
        mov cx, 1
        mov ah, 0FFh
        int 10h
        mov ax, [fe_seg]
        mov di, 160 * 13 + 4
        call hexw
        call key
        ret
hexw:   mov cx, 4
.h1:    rol ax, 1
        rol ax, 1
        rol ax, 1
        rol ax, 1
        push ax
        and al, 0Fh
        add al, '0'
        cmp al, '9'
        jbe .h2
        add al, 7
.h2:    mov ah, 0Eh
        mov [es:di], al
        mov byte [es:di + 1], 0Eh
        add di, 2
        pop ax
        loop .h1
        ret
key:    xor ah, ah
        int 16h
        ret
put:    lodsb
        or al, al
        jz .r
        mov ah, 07h
        stosw
        jmp put
.r:     ret
t1:     db 'DOS/V call test: FEh, FFh, mode 73h.  Row 1 written, then AH=0FFh.', 0
t2:     db 93h, 0FAh, 96h, 7Bh, 8Ch, 0EAh, ' Shift-JIS row, then AH=0FFh', 0
t4:     db 'BIOS teletype (INT 10h AH=0Eh) in the same screen', 0
t3:     db 'This row was written without AH=0FFh (full compare every 8th tick).', 0
vseg:   dw 0
mode_ret: db 0
fe_seg: dw 0
fe_off: dw 0
cx_ret: dw 0
dl_ret: db 0
