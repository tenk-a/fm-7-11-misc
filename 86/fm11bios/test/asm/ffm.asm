; FFM.COM - the cost of the flush with and without INT 10h AH=0FFh (needs the I variant built with -DVMEASURE: INT 10h AH=0F1h/0F2h)
; times are PTM counts (9.7 kHz, 103 us; 533 counts = one tick = 54.9 ms), all values hex:
;   idle1: sum n     5 s nothing changes, AH=0FFh never used: all 2000 cells are compared on every flush (n flushes, sum of their times)
;   idle2: sum n     the same after one AH=0FFh call: only the reported range (none) is compared, a full compare on every 8th flush
;   upd  : sum n     5 s, 20 times a second one cell is changed and reported with AH=0FFh
;   full : sum n     5 s, the same without AH=0FFh (after a mode change; then all cells are compared)
        bits 16
        cpu 8086
        org 100h
        mov ax, 0003h
        int 10h
        mov si, m_i1
        call measure
        mov ax, 0B800h
        mov es, ax
        xor di, di
        mov cx, 1
        mov ah, 0FFh
        int 10h
        mov si, m_i2
        call measure
        ; upd: change one cell every 3 ticks and report it
        mov ah, 0F2h
        int 10h
        mov ah, 0F1h
        int 10h
        mov [n0], ax
        mov ax, 40h
        mov es, ax
        mov bx, [es:6Ch]
        mov bp, 0
.u:     mov ax, [es:6Ch]
        sub ax, bx
        cmp ax, 91
        jae .ue
        test ax, ax
        jz .u
        mov cx, 3
        xor dx, dx
        mov ax, [es:6Ch]
        sub ax, bx
        div cx
        cmp dx, 0
        jne .u
        cmp ax, bp
        je .u
        mov bp, ax
        mov ax, 0B800h
        push es
        mov es, ax
        inc byte [es:0]
        xor di, di
        mov cx, 1
        mov ah, 0FFh
        int 10h
        pop es
        jmp .u
.ue:    mov ah, 0F1h
        int 10h
        sub ax, [n0]
        mov [n1], ax
        mov [s1], dx
        mov si, m_up
        call report
        ; full: INT 10h AH=0Fh/03h do not write: use AH=09h (a write) once per 3 ticks instead of AH=0FFh
        mov ah, 0F2h
        int 10h
        mov ah, 0F1h
        int 10h
        mov [n0], ax
        mov ax, 40h
        mov es, ax
        mov di, [es:6Ch]
        mov bp, 0
.f:     mov ax, [es:6Ch]
        sub ax, di
        cmp ax, 91
        jae .fe
        xor dx, dx
        mov cx, 3
        div cx
        cmp dx, 0
        jne .f
        cmp ax, bp
        je .f
        mov bp, ax
        mov ax, 0B800h
        push es
        mov es, ax
        inc byte [es:0]
        pop es
        mov ah, 02h                     ; a call that is not a write: no full compare is forced by it ...
        xor bh, bh
        xor dx, dx
        int 10h
        mov ax, 0B800h                  ; ... and the FFh-using program changes a cell without reporting it
        jmp .f
.fe:    mov ah, 0F1h
        int 10h
        sub ax, [n0]
        mov [n1], ax
        mov [s1], dx
        mov si, m_full
        call report
        mov bx, [outp]
        mov byte [bx], '$'
        mov dx, outbuf
        mov ah, 9
        int 21h
        ret
; SI = the label: 5 s, then the label, the sum of the flush times and the number of flushes
measure:
        push si
        mov ah, 0F2h
        int 10h
        mov ah, 0F1h
        int 10h
        mov [n0], ax
        call wait5
        mov ah, 0F1h
        int 10h
        sub ax, [n0]
        mov [n1], ax
        mov [s1], dx
        pop si
report: call puts
        mov ax, [s1]
        call pw
        mov ax, [n1]
        call pw
        call nl
        ret
wait5:  mov ax, 40h
        mov es, ax
        mov bx, [es:6Ch]
.l:     mov ax, [es:6Ch]
        sub ax, bx
        cmp ax, 91
        jb .l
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
pb:     push ax
        mov cl, 4
        shr al, cl
        call pn
        pop ax
        and al, 0Fh
pn:     add al, '0'
        cmp al, '9'
        jbe .o
        add al, 7
.o:     mov dl, al
        call putc
        ret
m_i1:   db 'idle1: ', 0
m_i2:   db 'idle2: ', 0
m_up:   db 'upd  : ', 0
m_full: db 'noffh: ', 0
n0:     dw 0
n1:     dw 0
s1:     dw 0
outp:   dw outbuf
outbuf: times 400 db 0
