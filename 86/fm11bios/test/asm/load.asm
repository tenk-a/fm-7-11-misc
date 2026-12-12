; LOAD.COM - the cost of the B800 -> sub CPU transfer (needs the I variant built with -DVMEASURE: INT 10h AH=0F1h/0F2h)
; times are PTM counts (9.7 kHz, 103 us; 533 counts = one tick = 54.9 ms).  Prints, all values in hex:
;   idle : sum n          5 s with nothing changing: the sum of the flush times and the number of flushes
;   c=cells t=counts      4 repeats of "change 1 / 80 / 1000 / 2000 cells, time of the flush that sent them"
;   full : iter n sum     5 s rewriting the whole screen all the time: loop iterations, flushes, sum of the flush times
;   scrl : iter n sum     5 s scrolling the screen by one line all the time (INT 10h AH=06)
        bits 16
        cpu 8086
        org 100h
        mov ax, 0003h
        int 10h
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
        mov si, m_idle
        call puts
        mov ax, [s1]
        call pw
        mov ax, [n1]
        call pw
        call nl
        ; changes of 1, 80, 1000, 2000 cells, 4 times each
        mov word [cnt], 1
.sz:    mov si, m_c
        call puts
        mov ax, [cnt]
        call pw
        call nl
        mov word [nrep], 4
.rp:    call change
        dec word [nrep]
        jnz .rp
        mov ax, [cnt]
        cmp ax, 1
        jne .n1
        mov word [cnt], 80
        jmp .sz
.n1:    cmp ax, 80
        jne .n2
        mov word [cnt], 1000
        jmp .sz
.n2:    cmp ax, 1000
        jne .n3
        mov word [cnt], 2000
        jmp .sz
.n3:    ; sustained full-screen rewrite
        mov ah, 0F2h
        int 10h
        mov ah, 0F1h
        int 10h
        mov [n0], ax
        xor bp, bp                      ; iterations
        mov ax, 40h
        mov es, ax
        mov bx, [es:6Ch]
        mov [t0], bx
.f:     inc bp
        mov ax, 0B800h
        mov es, ax
        xor di, di
        mov ax, bp
        mov ah, 07h
        mov cx, 2000
        rep stosw
        mov ax, 40h
        mov es, ax
        mov ax, [es:6Ch]
        sub ax, [t0]
        cmp ax, 91
        jb .f
        mov si, m_full
        call report
        ; sustained scrolling
        mov ah, 0F2h
        int 10h
        mov ah, 0F1h
        int 10h
        mov [n0], ax
        xor bp, bp
        mov ax, 40h
        mov es, ax
        mov bx, [es:6Ch]
        mov [t0], bx
.s:     inc bp
        mov ax, 0601h
        mov bh, 07h
        xor cx, cx
        mov dx, 184Fh
        int 10h
        mov ax, 0B800h
        mov es, ax
        mov di, 3840
        mov ax, bp
        mov ah, 07h
        mov cx, 80
        rep stosw
        mov ax, 40h
        mov es, ax
        mov ax, [es:6Ch]
        sub ax, [t0]
        cmp ax, 91
        jb .s
        mov si, m_scrl
        call report
        mov ax, 0003h
        int 10h
        mov bx, [outp]
        mov byte [bx], '$'
        mov dx, outbuf
        mov ah, 9
        int 21h
        ret

report: ; SI = label; BP = iterations
        push si
        mov ah, 0F1h
        int 10h
        sub ax, [n0]
        mov [n1], ax
        mov [s1], dx
        pop si
        call puts
        mov ax, bp
        call pw
        mov ax, [n1]
        call pw
        mov ax, [s1]
        call pw
        jmp nl

; change [cnt] cells at the start of row 5 (a different character each time), wait for the flush that sends them
change: mov ah, 0F1h
        int 10h
        mov [n0], ax
        mov ax, 0B800h
        mov es, ax
        mov di, 160 * 5
        inc byte [pat]
        mov al, [pat]
        mov ah, 07h
        mov cx, [cnt]
        rep stosw
        mov word [tm], 60
        mov ax, 40h
        mov es, ax
        mov ax, [es:6Ch]
        mov [t0], ax
.w:     mov ah, 0F1h
        int 10h
        cmp ax, [n0]
        jne .got
        mov ax, 40h
        mov es, ax
        mov ax, [es:6Ch]
        sub ax, [t0]
        cmp ax, 40
        jb .w
        mov si, m_to
        call puts
        jmp nl
.got:   mov [lt], bx
        mov [lc], cx
        mov si, m_cc
        call puts
        mov ax, [lc]
        call pw
        mov si, m_tt
        call puts
        mov ax, [lt]
        call pw
        jmp nl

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
m_idle: db 'idle : ', 0
m_c:    db 'cells=', 0
m_cc:   db ' c=', 0
m_tt:   db ' t=', 0
m_to:   db ' (no flush)', 0
m_full: db 'full : ', 0
m_scrl: db 'scrl : ', 0
n0:     dw 0
n1:     dw 0
s1:     dw 0
cnt:    dw 0
nrep:   dw 0
t0:     dw 0
tm:     dw 0
lt:     dw 0
lc:     dw 0
pat:    db 'a'
outp:   dw outbuf
outbuf: times 700 db 0
