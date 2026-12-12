; FMEMS - minimal LIM EMS (INT 67h) manager for the shim

EMSMAX  equ     32                      ; handles (0 = the operating system)
%ifndef EMSBASE
%define EMSBASE 0C000h
%endif

; ---- the pool: AX = shim segment on entry is not needed (CS); call from init with DS = CS
ems_init:
        push    ax
        push    bx
        push    cx
        push    ds
        push    es
        push    cs
        pop     ds                      ; the variables are in the shim segment
        mov     bx, EMSBASE             ; the pool starts at C000h (D800h with the high DOS), or at the end of the DOS memory if that is higher
        mov     ax, [memkb]
        mov     cl, 6
        shl     ax, cl                  ; the end of the DOS memory in paragraphs
        cmp     ax, bx
        jbe     .b
        mov     bx, ax
.b:
        mov     ax, cs                  ; the shim is the end of the pool ...
%ifdef UNIFIED
        cmp     byte [vhi], 0
        je      .nh
        sub     ax, 1400h               ; ... or the high DOS (the shim segment minus 80KB: see build/build-hi.ps1)
.nh:
%else
%ifdef HI
        sub     ax, 1400h               ; ... or the high DOS (the shim segment minus 80KB: see build/build-hi.ps1)
%endif
%endif
        sub     ax, bx
        jbe     .none
        mov     cl, 10
        shr     ax, cl                  ; 16KB pages
        jz      .none
        cmp     ax, 64
        jbe     .n
        mov     ax, 64
.n:     mov     [emsN], al
        mov     [emsbase], bx
        xor     ax, ax
        mov     es, ax
        mov     word [es:67h * 4], int67 - ems_base16
        mov     ax, cs
        add     ax, (ems_base16 - $$) >> 4
        mov     [es:67h * 4 + 2], ax    ; segment:offset such that segment:000A is the signature
.none:  pop     es
        pop     ds
        pop     cx
        pop     bx
        pop     ax
        ret

        align   16
ems_base16:
        times   10 db 0
        db      'EMMXXXX0'              ; ems_base16 + 0Ah: the device name that EMS programs look for
int67:  push    ds
        push    ax
        mov     ax, cs                  ; CS is the shifted segment (the signature): DS = the shim segment
        sub     ax, (ems_base16 - $$) >> 4
        mov     ds, ax
        pop     ax
        cld
        cmp     ah, 40h
        je      e40
        cmp     ah, 41h
        je      e41
        cmp     ah, 42h
        je      e42
        cmp     ah, 43h
        je      e43
        cmp     ah, 44h
        je      e44
        cmp     ah, 45h
        je      e45
        cmp     ah, 46h
        je      e46
        cmp     ah, 47h
        je      e47
        cmp     ah, 48h
        je      e47
        cmp     ah, 4Bh
        je      e4B
        cmp     ah, 4Ch
        je      e4C
        cmp     ah, 4Dh
        je      e4D
        cmp     ah, 4Eh
        je      e4E
        cmp     ah, 58h
        je      e58
        mov     ah, 84h                 ; function not defined
ex:     pop     ds
        iret

e40:                                    ; get status
e47:                                    ; save / restore the page map: the map never changes
        xor     ah, ah
        jmp     ex
e41:    mov     bx, [emsbase]           ; the page frame segment
        xor     ah, ah
        jmp     ex
e46:    mov     al, 40h                 ; version 4.0
        xor     ah, ah
        jmp     ex
e42:    push    cx                      ; BX = unallocated pages, DX = all pages
        push    si
        xor     bx, bx
        xor     cx, cx
        mov     cl, [emsN]
        mov     dx, cx
        mov     si, emsown
.l:     cmp     byte [si], 0
        jne     .u
        inc     bx
.u:     inc     si
        loop    .l
        pop     si
        pop     cx
        xor     ah, ah
        jmp     ex
e43:    push    cx                      ; allocate BX pages: DX = the handle
        push    si
        push    di
        mov     ah, 89h
        or      bx, bx
        jz      .o
        xor     cx, cx
        mov     cl, [emsN]
        mov     ah, 87h
        cmp     bx, cx
        ja      .o
        mov     dx, 1
.fh:    cmp     dx, EMSMAX
        jae     .nh
        mov     si, dx
        cmp     byte [emshc + si], 0FFh
        je      .gh
        inc     dx
        jmp     .fh
.nh:    mov     ah, 85h
        jmp     .o
.gh:    xor     di, di                  ; first fit: the first run of BX free pages
.ts:    mov     ax, di
        add     ax, bx
        cmp     ax, cx
        ja      .nf
        mov     si, di
        push    cx
        mov     cx, bx
.ck:    cmp     byte [emsown + si], 0
        jne     .busy
        inc     si
        loop    .ck
        pop     cx
        jmp     short .fd
.busy:  pop     cx
        inc     di
        jmp     .ts
.nf:    mov     ah, 88h
        jmp     .o
.fd:    mov     si, di
        push    cx
        mov     cx, bx
.mk:    mov     [emsown + si], dl
        inc     si
        loop    .mk
        pop     cx
        mov     si, dx
        mov     [emshc + si], bl
        mov     ax, di
        mov     [emshs + si], al
        xor     ah, ah
.o:     pop     di
        pop     si
        pop     cx
        jmp     ex
e44:    push    si                      ; map: AL = physical page, BX = logical page, DX = handle
        push    cx
        mov     ah, 83h
        cmp     dx, EMSMAX
        jae     .o
        mov     si, dx
        cmp     byte [emshc + si], 0FFh
        je      .o
        xor     ah, ah
        cmp     bx, 0FFFFh              ; unmap: nothing to do
        je      .o
        mov     ah, 8Ah                 ; the logical page is not in the handle
        xor     ch, ch
        mov     cl, [emshc + si]
        cmp     bx, cx
        jae     .o
        mov     ah, 8Bh                 ; the physical page does not exist
        cmp     al, [emsN]
        jae     .o
        mov     cl, bl
        add     cl, [emshs + si]        ; the pool page of that logical page
        mov     ah, 8Ah                 ; it does not live there: this EMS cannot move pages
        cmp     cl, al
        jne     .o
        xor     ah, ah
.o:     pop     cx
        pop     si
        jmp     ex
e45:    push    si                      ; deallocate the handle DX
        push    cx
        mov     ah, 83h
        cmp     dx, 1
        jb      .o
        cmp     dx, EMSMAX
        jae     .o
        mov     si, dx
        cmp     byte [emshc + si], 0FFh
        je      .o
        mov     byte [emshc + si], 0FFh
        xor     ch, ch
        mov     cl, [emsN]
        mov     si, emsown
.l:     cmp     [si], dl
        jne     .n
        mov     byte [si], 0
.n:     inc     si
        loop    .l
        xor     ah, ah
.o:     pop     cx
        pop     si
        jmp     ex
e4B:    push    cx                      ; BX = the number of open handles (the operating system's handle 0 counts)
        push    si
        mov     bx, 1
        mov     cx, EMSMAX - 1
        mov     si, emshc + 1
.l:     cmp     byte [si], 0FFh
        je      .n
        inc     bx
.n:     inc     si
        loop    .l
        pop     si
        pop     cx
        xor     ah, ah
        jmp     ex
e4C:    push    si                      ; BX = the pages of the handle DX
        xor     bx, bx
        xor     ah, ah
        or      dx, dx
        jz      .o
        mov     ah, 83h
        cmp     dx, EMSMAX
        jae     .o
        mov     si, dx
        cmp     byte [emshc + si], 0FFh
        je      .o
        mov     bl, [emshc + si]
        xor     ah, ah
.o:     pop     si
        jmp     ex
e4D:    push    cx                      ; ES:DI = array of (handle, pages); BX = the number of handles
        push    dx
        push    si
        push    di
        xor     bx, bx
        xor     dx, dx
.l:     cmp     dx, EMSMAX
        jae     .d
        mov     si, dx
        or      dx, dx
        jz      .use
        cmp     byte [emshc + si], 0FFh
        je      .nx
.use:   mov     ax, dx
        stosw
        xor     ax, ax
        or      dx, dx
        jz      .z
        mov     al, [emshc + si]
.z:     stosw
        inc     bx
.nx:    inc     dx
        jmp     .l
.d:     pop     di
        pop     si
        pop     dx
        pop     cx
        xor     ah, ah
        jmp     ex
e4E:    cmp     al, 3                   ; page map get/set: there is no map; the size is 0
        jne     .o
        xor     al, al
.o:     xor     ah, ah
        jmp     ex
e58:    push    bx                      ; mappable physical pages: AL = 0 the array at ES:DI, 1 the count; CX = the count
        push    dx
        xor     cx, cx
        mov     cl, [emsN]
        cmp     al, 1
        je      .ok
        mov     ah, 8Fh
        cmp     al, 0
        jne     .o
        mov     bx, [emsbase]
        xor     dx, dx
        push    cx
.f:     mov     ax, bx
        stosw
        mov     ax, dx
        stosw
        add     bx, 400h
        inc     dx
        loop    .f
        pop     cx
.ok:    xor     ah, ah
.o:     pop     dx
        pop     bx
        jmp     ex

emsN:   db      0                       ; pool pages (0 = no EMS)
emsbase: dw     0                       ; the segment of the pool
emsown: times 64 db 0                   ; per pool page: the owning handle, 0 = free
emshc:  times EMSMAX db 0FFh            ; per handle: pages, FFh = unused
emshs:  times EMSMAX db 0               ; per handle: its first pool page
