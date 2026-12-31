; FMDW.SYS - DOS block driver for a DriveWire 3 disk via the USART

        bits    16
        cpu     8086
        org     0

SIOD    equ     0FD06h
SIOC    equ     0FD07h
NSEC    equ     36                      ; the first bytes of the volume: up to the end of the BPB

        dd      -1                      ; the next driver
        dw      0                       ; a block device, no 32-bit sectors, not removable
        dw      strategy
        dw      interrupt
units:  db      1                       ; the number of units
        db      0, 0, 0, 0, 0, 0, 0

rh:     dw      0, 0                    ; the request header

strategy:
        mov     [cs:rh], bx
        mov     [cs:rh + 2], es
        retf

interrupt:
        push    ax
        push    bx
        push    cx
        push    dx
        push    si
        push    di
        push    bp
        push    ds
        push    es
        cld
        push    cs
        pop     ds
        les     bx, [rh]
        mov     al, [es:bx + 2]         ; the command
        cmp     al, 4
        je      cmd_rw
        cmp     al, 8
        je      cmd_rw
        cmp     al, 9
        je      cmd_rw
        cmp     al, 1
        je      cmd_media
        cmp     al, 2
        je      cmd_bpb
        or      al, al
        jz      cmd_init
        mov     ax, 8103h               ; error: unknown command
        jmp     short done
cmd_media:
        call    dw_chk
        jc      done
        les     bx, [rh]
        mov     [es:bx + 0Eh], al
        jmp     short ok
cmd_bpb:
        call    dw_chk
        jc      done
        les     bx, [rh]
        mov     word [es:bx + 12h], bpb
        mov     [es:bx + 14h], cs
ok:     mov     ax, 0100h
done:   mov     dx, 40h
        mov     es, dx
        mov     byte [es:0F4h], 0       ; the shim may update the screen at the tick again
        les     bx, [rh]
        mov     [es:bx + 3], ax
        pop     es
        pop     ds
        pop     bp
        pop     di
        pop     si
        pop     dx
        pop     cx
        pop     bx
        pop     ax
        retf

; read (4) or write (8, 9): ES:BX = the request header: +0Eh the transfer address, +12h the sector count, +14h the first sector
cmd_rw: call    dw_quiet
        cmp     byte [dw_new], 0
        je      .go
        call    dw_look
        jc      .no
        je      .go
        mov     ax, 8102h               ; another volume: not ready until DOS asks for the media
.no:    les     bx, [rh]
        mov     word [es:bx + 12h], 0
        jmp     done
.go:    les     bx, [rh]
        mov     cx, [es:bx + 12h]
        mov     ax, [es:bx + 14h]
        cmp     ax, 0FFFFh
        je      .bad                    ; (32-bit sector numbers: not announced in the attribute)
        mov     dl, [es:bx + 2]
        mov     [op], dl
        xor     dx, dx
        shl     ax, 1
        rcl     dx, 1                   ; the DriveWire sector: 256 bytes
        mov     [dw_lsnl], ax
        mov     [dw_lsnh], dl
        mov     [cnt], cx
        les     di, [es:bx + 0Eh]       ; the buffer
        mov     si, di
        xor     ax, ax
        mov     [dw_done], ax
.lp:    cmp     word [cnt], 0
        je      ok
        cmp     byte [op], 4
        je      .rd
        call    dw_wr256
        jc      .e
        call    dw_next
        call    dw_wr256
        jc      .e
        jmp     short .nx
.rd:    call    dw_rd256
        jc      .e
        call    dw_next
        call    dw_rd256
        jc      .e
.nx:    call    dw_next
        inc     word [dw_done]
        dec     word [cnt]
        jmp     .lp
.e:     les     bx, [rh]
        mov     ax, [dw_done]
        mov     [es:bx + 12h], ax       ; the sectors done
        mov     byte [dw_new], 1
        mov     ax, 810Bh               ; read fault
        cmp     byte [op], 4
        je      done
        mov     ax, 810Ah               ; write fault
        jmp     done
.bad:   mov     ax, 8108h               ; sector not found
        jmp     done

; no screen update at the tick (it would cost received bytes)
dw_quiet:
        push    es
        mov     dx, 40h
        mov     es, dx
        mov     byte [es:0F4h], 1
        pop     es
        ret

; the first sector of the image -> ES:DI; no answer at all: give up at once.  CF = failed
dw_first:
        xor     ax, ax
        mov     [dw_lsnl], ax
        mov     [dw_lsnh], al
        mov     [dw_heard], al
        mov     byte [dw_ntry], 1
        call    dw_rd256
        mov     byte [dw_ntry], 5
        jnc     .r
        cmp     byte [dw_heard], 0      ; the host answered something: try again as usual
        stc
        je      .r
        call    dw_rd256
.r:     ret

; [dw_new] = 1: read the BPB of the image again -> nsec.  CF = failed, AX = the error; ZF = the same as bpb
dw_look:
        call    dw_quiet
        push    es
        push    cs
        pop     es
        mov     di, nsec
        mov     word [dw_lim], 256 - NSEC
        call    dw_first
        mov     word [dw_lim], 0
        mov     ax, 8102h               ; not ready
        jc      .r
        mov     al, 7                   ; unknown media
        cmp     word [nsec + 0Bh], 512
        jne     .bad
        cmp     word [nsec + 13h], 0
        je      .bad
        mov     si, nsec + 0Bh
        mov     di, bpb
        mov     cx, 25
        repe cmpsb
        clc
        jne     .r
        mov     byte [dw_new], 0
        jmp     short .r
.bad:   stc
.r:     pop     es
        ret

; the media check: AL = 1 not changed (a fixed disk), 0FFh = the image has another BPB, which is in bpb now; CF = failed, AX = the error
dw_chk: cmp     byte [dw_new], 0
        je      .same
        call    dw_look
        jc      .r
        je      .same
        push    es
        push    cs
        pop     es
        mov     si, nsec + 0Bh
        mov     di, bpb
        mov     cx, 25
        rep movsb
        pop     es
        mov     [dw_new], cl
        mov     al, 0FFh
        clc
        ret
.same:  mov     al, 1
        clc
.r:     ret

dw_next:
        add     word [dw_lsnl], 1
        adc     byte [dw_lsnh], 0
        ret

; AL -> the USART; CF = time-out.  CX, DX, AH changed
dw_tx:  mov     ah, al
        mov     dx, SIOC
        xor     cx, cx
.w:     in      al, dx
        test    al, 1                   ; the transmitter is ready
        jnz     .s
        loop    .w
        stc
        ret
.s:     mov     al, ah
        mov     dx, SIOD
        out     dx, al
        clc
        ret

; the USART -> AL; CF = time-out.  CX, DX changed
dw_rx:  mov     dx, SIOC
        xor     cx, cx
.w:     in      al, dx
        test    al, 2                   ; a byte is there
        jnz     .g
        loop    .w
        stc
        ret
.g:     mov     dx, SIOD
        in      al, dx
        mov     byte [dw_heard], 1
        clc
        ret

; the USART -> AL with a longer wait (the first byte of an answer); CF = time-out
dw_rx1: mov     byte [dw_w], 8
.l:     call    dw_rx
        jnc     .r
        dec     byte [dw_w]
        jnz     .l
        stc
.r:     ret

; throw away what the server still sends (until the line is quiet for a while), reset the error flags of the USART
dw_drain:
        mov     dx, SIOC
        mov     al, 37h
        out     dx, al
.l:     mov     dx, SIOC
        xor     cx, cx
.w:     in      al, dx
        test    al, 2
        jnz     .g
        loop    .w
        ret
.g:     mov     dx, SIOD
        in      al, dx
        jmp     .l

; initialize the USART on the first use whatever DSR is, and again each time DSR comes up (the emulator ignores the
; commands while no terminal is connected); 00h x 3 then 42h (reset, DTR kept) resets the 8251 from any state (the same as sioinit of
; the shim).  AX, DX kept
dw_sio: push    ax
        push    dx
        mov     dx, SIOC
        in      al, dx
        and     al, 80h
        mov     ah, [dw_init]           ; bit 7: DSR the last time, bit 0: initialized once
        or      al, 1
        mov     [dw_init], al
        test    ah, 1
        jz      .go
        not     ah
        and     al, ah
        test    al, 80h
        jz      .r
.go:    xor     al, al
        out     dx, al
        out     dx, al
        out     dx, al
        mov     al, 42h
        out     dx, al
        mov     al, 4Eh
        out     dx, al
        mov     al, 27h
        out     dx, al
.r:     pop     dx
        pop     ax
        ret

; the request: AL = the opcode, drive 0, the 3 bytes of [dw_lsnh]:[dw_lsnl]; CF = time-out
dw_req: call    dw_sio
        call    dw_tx
        jc      .r
        xor     al, al
        call    dw_tx
        jc      .r
        mov     al, [dw_lsnh]
        call    dw_tx
        jc      .r
        mov     al, byte [dw_lsnl + 1]
        call    dw_tx
        jc      .r
        mov     al, byte [dw_lsnl]
        call    dw_tx
.r:     ret

; one DriveWire sector (256 bytes) at [dw_lsn] -> ES:DI (DI advances), without the last [dw_lim] bytes; CF = failed
dw_rd256:
        mov     al, [dw_ntry]
        mov     [dw_try], al
.again: push    di
        mov     al, [dw_rdop]
        call    dw_req
        jc      .dead
        xor     bx, bx                  ; the sum
        mov     bp, 256
        call    dw_rx1
        jmp     short .g
.b:     call    dw_rx
.g:     jc      .fail
        cmp     bp, [dw_lim]
        jbe     .n
        stosb
.n:
        add     bl, al
        adc     bh, 0
        dec     bp
        jnz     .b
        mov     al, bh
        call    dw_tx
        jc      .fail
        mov     al, bl
        call    dw_tx
        jc      .fail
        call    dw_rx1
        jc      .fail
        or      al, al
        jz      .ok
        jmp     short .fail             ; E$CRC
.dead:  pop     di                      ; the request could not even be sent (no host): no more tries
        mov     byte [dw_rdop], 0D2h
        stc
        ret
.fail:  pop     di
        mov     bp, 6                   ; zeros: they end what the server still waits for (up to 4 request bytes, then
.z:     xor     al, al                  ; the 2 sum bytes); the rest are OP_NOP to an idle server
        call    dw_tx
        dec     bp
        jnz     .z
        mov     byte [dw_rdop], 0F2h    ; OP_REREADEX
        call    dw_drain
        dec     byte [dw_try]
        jnz     .again
        mov     byte [dw_rdop], 0D2h
        stc
        ret
.ok:    add     sp, 2                   ; (the saved DI)
        mov     byte [dw_rdop], 0D2h
        clc
        ret

; one DriveWire sector at [dw_lsn] <- ES:SI (SI advances); CF = failed
dw_wr256:
        mov     byte [dw_try], 5
.again: push    si
        mov     al, [dw_wrop]
        call    dw_req
        jc      .dead
        xor     bx, bx
        mov     bp, 256
.b:     es lodsb
        add     bl, al
        adc     bh, 0
        call    dw_tx
        jc      .fail
        dec     bp
        jnz     .b
        mov     al, bh
        call    dw_tx
        jc      .fail
        mov     al, bl
        call    dw_tx
        jc      .fail
        call    dw_rx1
        jc      .fail
        or      al, al
        jz      .ok
        jmp     short .fail             ; E$CRC
.dead:  pop     si
        mov     byte [dw_wrop], 57h
        stc
        ret
.fail:  pop     si
        mov     byte [dw_wrop], 77h     ; OP_REWRITE
        call    dw_drain
        dec     byte [dw_try]
        jnz     .again
        mov     byte [dw_wrop], 57h
        stc
        ret
.ok:    add     sp, 2
        mov     byte [dw_wrop], 57h
        clc
        ret

bpbptr: dw      bpb                     ; the array of BPB pointers (one unit)
bpb:    times 25 db 0                   ; the BPB of the volume (the DOS 4 form: 25 bytes), copied from the first sector at the init
op:     db      0
cnt:    dw      0
dw_lsnl: dw     0
dw_lsnh: db     0
dw_done: dw     0
dw_try: db      0
dw_ntry: db     5
dw_w:   db      0
dw_heard: db    0
dw_init: db     0
dw_rdop: db     0D2h
dw_wrop: db     57h
dw_lim: dw      0
dw_new: db      0                       ; 1: look at the BPB before the next use (no host at the init, or a request failed)
nsec:   times NSEC db 0

; ---- the init (not resident: the break address is here)
cmd_init:
        mov     dx, msg_hello
        mov     ah, 9
        int     21h
        mov     ax, cs
        mov     es, ax
        mov     di, secbuf
        call    dw_first                ; the first sector of the image: 2 DriveWire sectors
        jc      .nodisk
        call    dw_next
        call    dw_rd256
        jc      .nodisk
        cmp     word [secbuf + 1FEh], 0AA55h
        jne     .nobpb
        cmp     word [secbuf + 0Bh], 512
        jne     .nobpb                  ; only 512-byte sectors
        mov     si, secbuf + 0Bh
        mov     di, bpb
        mov     cx, 25
        rep movsb
        cmp     word [bpb + 8], 0       ; the total sectors (16 bit: the volume is at most 65535 sectors)
        je      .nobpb
.inst:  les     bx, [rh]
        mov     byte [es:bx + 0Dh], 1   ; one unit
        mov     word [es:bx + 0Eh], cmd_init    ; the break address
        mov     [es:bx + 10h], cs
        mov     word [es:bx + 12h], bpbptr      ; the BPB pointer array
        mov     [es:bx + 14h], cs
        mov     al, [es:bx + 16h]       ; the drive letter (0 = A:)
        add     al, 'A'
        mov     [msg_drive], al
        mov     dx, msg_drive
        mov     ah, 9
        int     21h
        mov     ax, 0100h
        jmp     done
.nodisk: mov    dx, msg_nodisk          ; no host yet: the drive is installed with the BPB of mkdwdisk's image (the host can start later)
        mov     ah, 9
        int     21h
        mov     si, defbpb
        mov     di, bpb
        mov     cx, 25
        rep movsb
        mov     byte [dw_new], 1
        jmp     .inst
.nobpb: mov     dx, msg_nobpb
.fail:  mov     ah, 9
        int     21h
        les     bx, [rh]
        mov     byte [es:bx + 0Dh], 0   ; no units: the driver is not installed
        mov     word [es:bx + 0Eh], 0
        mov     [es:bx + 10h], cs
        mov     word [es:bx + 12h], bpbptr
        mov     [es:bx + 14h], cs
        mov     ax, 0100h
        jmp     done

msg_hello: db   'FMDW: DriveWire disk', 13, 10, '$'
msg_drive: db   'A: is the DriveWire disk', 13, 10, '$'
msg_nodisk: db  'FMDW: no answer from the DriveWire server (the disk waits for it)', 13, 10, '$'
defbpb: dw      512
        db      16
        dw      1
        db      2
        dw      224, 61479
        db      0F8h
        dw      12, 32, 16
        dd      0, 0
msg_nobpb: db   'FMDW: the image has no FAT volume with 512-byte sectors (mkdwdisk)', 13, 10, '$'
secbuf: times 512 db 0
