; C40.COM - the 40x25 text mode (INT 10h AX=0001h) in a single byte mode: BIOS/DOS output with the wrap at 40 columns, direct writes to B800h with 40 cells
; per row, scrolling; page 2: back to 80x25 (AX=0003h).
        bits 16
        cpu 8086
        org 100h
        mov dx, 0FDA0h
        mov al, 0Fh
        out dx, al
        mov ax, 0001h
        int 10h                         ; 40x25
        mov ah, 0Fh
        int 10h
        mov [cols], ah
        mov [mode], al
        mov dx, msg1
        mov ah, 9
        int 21h
        ; direct: a frame in B800h with 40 cells per row
        mov ax, 0B800h
        mov es, ax
        mov di, 40 * 2 * 8              ; row 8
        mov al, 0DAh
        mov ah, 0Eh
        stosw
        mov al, 0C4h
        mov cx, 38
        rep stosw
        mov al, 0BFh
        stosw
        mov di, 40 * 2 * 9
        mov al, 0B3h
        stosw
        mov di, 40 * 2 * 9 + 39 * 2
        stosw
        mov di, 40 * 2 * 10
        mov al, 0C0h
        stosw
        mov al, 0C4h
        mov cx, 38
        rep stosw
        mov al, 0D9h
        stosw
        mov ah, 02h
        xor bh, bh
        mov dx, 0C00h                   ; row 12, column 0
        int 10h
        mov dx, msg2
        mov ah, 9
        int 21h
        ; the mode and the columns as the BIOS says them: 'cols=28 mode=01' in hex
        mov al, [cols]
        call hexb
        mov al, [mode]
        call hexb
        call key
        mov ax, 0003h
        int 10h
        mov dx, msg3
        mov ah, 9
        int 21h
        call key
        ret
key:    xor ah, ah
        int 16h
        ret
hexb:   push ax
        mov cl, 4
        shr al, cl
        call hexn
        pop ax
        and al, 0Fh
hexn:   add al, '0'
        cmp al, '9'
        jbe .p
        add al, 7
.p:     mov dl, al
        mov ah, 2
        int 21h
        ret
msg1:   db '40x25: the text wraps at the 40th column; this line is longer than 40 characters.', 13, 10, '$'
msg2:   db 'frame above; cols+mode (hex): $'
msg3:   db '80x25 again: this line must NOT wrap before the 80th column: 0123456789 0123456789 0123456789', 13, 10, '$'
cols:   db 0
mode:   db 0
