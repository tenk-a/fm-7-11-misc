; EMS.COM - try the minimal EMS (INT 67h): signature, status, frame, pages, allocate, map, write/read through the frame, free
        bits 16
        cpu 8086
        org 100h
        ; the signature: the segment of the INT 67h vector, offset 0Ah
        xor ax, ax
        mov es, ax
        mov ax, [es:67h * 4 + 2]
        mov es, ax
        mov di, 0Ah
        mov si, sig
        mov cx, 8
        repe cmpsb
        mov ax, 1
        jne .nosig
        dec ax
.nosig: push ax
        mov si, m_sig
        call puts
        pop ax
        call pw
        call nl
        mov ah, 40h
        mov si, m_40
        call call67
        mov ah, 41h
        mov si, m_41
        call call67bx
        mov ah, 42h
        mov si, m_42
        call call67bxdx
        mov ah, 46h
        mov si, m_46
        call call67
        ; allocate 4 pages
        mov ah, 43h
        mov bx, 4
        mov si, m_43
        int 67h
        mov [h1], dx
        call report
        ; map logical 0..3 -> physical 0..3
        xor cx, cx
.map:   mov ah, 44h
        mov al, cl
        mov bx, cx
        mov dx, [h1]
        int 67h
        push cx
        mov si, m_44
        call report
        pop cx
        inc cx
        cmp cx, 4
        jb .map
        ; logical 1 -> physical 2 does not live there (8Ah)
        mov ah, 44h
        mov al, 2
        mov bx, 1
        mov dx, [h1]
        int 67h
        mov si, m_44x
        call report
        ; write and read through the frame (physical page 1 = frame + 4000h)
        mov ah, 41h
        int 67h
        add bx, 400h
        mov es, bx
        mov di, 0
        mov si, text
        mov cx, 6
.wr:    lodsb
        stosb
        loop .wr
        mov di, 0
        mov si, text
        mov cx, 6
        repe cmpsb
        mov ax, 1
        jne .rwno
        dec ax
.rwno:  push ax
        mov si, m_rw
        call puts
        pop ax
        call pw
        call nl
        ; a second handle: 2 pages, then deallocate both
        mov ah, 43h
        mov bx, 2
        int 67h
        mov [h2], dx
        mov si, m_43b
        call report
        mov ah, 4Bh
        int 67h
        mov si, m_4b
        call reportbx
        mov ah, 45h
        mov dx, [h2]
        int 67h
        mov si, m_45
        call report
        mov ah, 45h
        mov dx, [h1]
        int 67h
        mov si, m_45
        call report
        mov ah, 42h
        int 67h
        mov si, m_42
        call call67bxdx_after
        mov ax, 0B800h          ; show the text on a clean screen
        mov ax, 0003h
        int 10h
        mov bx, [outp]
        mov byte [bx], '$'
        mov dx, outbuf
        mov ah, 9
        int 21h
        ret

call67: int 67h
        jmp report
call67bx:
        int 67h
        jmp reportbx
call67bxdx:
        int 67h
call67bxdx_after:
        mov [rb], bx
        mov [rd], dx
        call puts
        mov ax, [rb]
        call pw
        mov ax, [rd]
        call pw
        jmp nl
reportbx:
        mov [rb], bx
        call puts
        mov ax, [rb]
        call pw
        jmp nl
report: mov [ra], ax                   ; SI = text, AH = status, DX = a handle where it matters
        mov [rd], dx
        call puts
        mov ax, [ra]
        mov al, ah
        xor ah, ah
        call pw
        mov ax, [rd]
        call pw
        jmp nl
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
sig:    db 'EMMXXXX0'
text:   db 'EMS OK'
m_sig:  db 'signature (0 = found): ', 0
m_40:   db '40 status  AH, DX: ', 0
m_41:   db '41 frame segment: ', 0
m_42:   db '42 free, total: ', 0
m_46:   db '46 version AH,DX: ', 0
m_43:   db '43 alloc 4 pages: AH, handle ', 0
m_44:   db '44 map k->k AH,handle ', 0
m_44x:  db '44 map 1->2 (expect 8A): ', 0
m_rw:   db 'write/read through the frame (0 = ok): ', 0
m_43b:  db '43 alloc 2 pages (2nd handle): ', 0
m_4b:   db '4B handles: ', 0
m_45:   db '45 free handle AH,handle: ', 0
ra:        dw 0
rb:        dw 0
rd:        dw 0
h1:     dw 0
h2:     dw 0
outp:   dw outbuf
outbuf: times 900 db 0
