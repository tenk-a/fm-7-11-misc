; FMBIOS - PC BIOS style shim (INT 10h-1Eh) for the FM-11 EX/BS

        bits    16
        cpu     8086
        org     0

%ifdef UNIFIED
%define VRAM_IBM
%define EMS
%define HAVE_W10
%endif
%ifndef VRAM_IBM
%define HAVE_W10
%endif
%ifndef VRAMTOP
%define VRAMTOP 640             ; -DVRAMTOP=736 gives the DOS the memory of the unused video areas A000h-B7FFFh (needs text mode only)
%endif

%ifndef CON_SUB
%ifndef CON_SERIAL
%define CON_SUB
%define CON_SERIAL
%endif
%endif
; SIOCON: the RS-232C can be the keyboard and the screen.  The unified shim has it only with -DSERCON (REM FM11=... SERIAL)
%ifdef CON_SERIAL
%ifdef UNIFIED
%ifdef SERCON
%define SIOCON
%endif
%else
%define SIOCON
%endif
%endif

; the shim runs at the top of the RAM (fmboot.asm probes it and loads the shim there): the DOS gets the memory below it
%ifdef UNIFIED
BOUNCE  equ     4000h                   ; 1KB buffer in the shim segment (the 17th KB of the unified shim; the 18th: KEYM, fmkey.asm)
%else
BOUNCE  equ     2B40h                   ; 512-byte buffer in the shim segment (after the image)
%endif
PTMCNT  equ     533                     ; PTM timer 2 counts of 9.7 kHz (Fm11.exe 1.2.4) per PC tick: 54.9 ms
STKTOP  equ     3F00h                   ; the private stack of the disk code (in the shim segment, 3DE0h-3EFFh: after KBLK of fmvram.asm)

FCMD    equ     0FD30h
FTRK    equ     0FD31h
FSEC    equ     0FD32h
FSID    equ     0FD34h
FDRV    equ     0FD35h
SUBCTL  equ     0FD05h
SHRAM   equ     0FC80h
SIOD    equ     0FD06h
SIOC    equ     0FD07h

%ifdef TRACE2
%define TRC2ON
%endif
%ifdef TRACE
%define TRC2ON
%endif
%ifdef TRC2ON
%macro TRC2 1
        push    ds
        push    ax
        push    cs
        pop     ds
        mov     al, %1
        call    con_out
        pop     ax
        pop     ds
%endmacro
%else
%macro TRC2 1
%endmacro
%endif
%ifdef TRACE
%macro TRC 1
        push    ds
        push    ax
        push    cs
        pop     ds
        mov     al, %1
        call    con_out
        pop     ax
        pop     ds
%endmacro
%else
%macro TRC 1
%endmacro
%endif

%ifdef STEPS                             ; a test: the steps of the init show a letter, a capital one a byte too (test/asm/steps.asm)
%macro STEP 1-2
        int3
        db      %1
%if %0 > 1
        dw      %2
%endif
%endmacro
%else
%macro STEP 1-2
%endmacro
%endif

entry:  jmp     init
        db      'FM11SHIM'
%ifdef UNIFIED
uxor:   db      0                       ; 2: booted from the 2D (init): INT 13h units 0, 1 = the 2D, 2, 3 = the 2HD
; the offset 0Bh: fmboothd.asm writes the next 5 bytes (80h, 1024 cylinders, and the drive that it was started from)
bootu:  db      0                       ; the INT 13h unit of the boot disk
h_tab:  dw      0                       ; the units 80h-83h (fmhdd.asm): the cylinders (0: none),
        db      20h, 0                  ;   MDCS = the DMA channel 2 and the pair of the drive, the unit in the pair
        times 12 db 0
%endif

; ------------------------------------------------------------------ init
init:   cli
%ifdef UNIFIED
        cmp     byte [7E15h], 0FDh      ; DS = 0: the media byte of the MS-DOS boot sector, FDh = the 2D boot disk (mkfm11dos --2d)
        jne     .u2
        mov     byte [cs:uxor], 2
.u2:
%endif
        mov     ax, cs
        mov     ds, ax
        call    calcmem
        mov     [v_es], cs              ; the physical address of the bounce buffer: for the DMA
        mov     word [v_bx], BOUNCE
        call    uadr
        mov     [b_dlo], ax
        mov     [b_bank], dl
        xor     ax, ax
        mov     es, ax
        mov     di, 400h                ; the BIOS data area: zero
        mov     cx, 128
        cld
        rep     stosw
        mov     [es:4F0h], cs           ; 0040:00F0: the segment of the shim = the end of the RAM (the high DOS of IO.SYS reads it)
%ifndef UNIFIED
        mov     word [es:410h], 00C1h   ; equipment (as INT 11h)
%endif
        mov     ax, [memkb]
        mov     [es:413h], ax           ; memory size in KB (as INT 12h)
        mov     al, 0FFh                ; mask every IRQ of the 8259 (the DOS has no handlers yet)
        out     1, al
        xor     di, di                  ; the vectors 00h-1Fh: a harmless IRET (INT 0: the trace)
        mov     cx, 32
%ifdef TRC2ON
        mov     bx, stubs
%define STUBLEN 5
%else
        mov     bx, dummy
%define STUBLEN 0
%endif
.fv:    mov     ax, bx
        stosw
        mov     ax, cs
        stosw
        add     bx, STUBLEN
        loop    .fv
%ifdef TRACE
        mov     word [es:0], int0
%endif
        mov     si, itab                ; the BIOS data area and the vectors of the table
        mov     cx, ITABN
.it:    lodsw
        xchg    ax, di
        lodsw
        stosw
        loop    .it
%macro setvec 2
        mov     word [es:%1 * 4], %2
%endmacro
%ifdef UNIFIED
%ifdef STEPS
        call    TAIL + 2560
%endif
        STEP    'a'
        call    cfgparse
        STEP    'C', m_med
        call    eq2d                    ; equipment (as INT 11h): 4 floppies, 2 without the other FDC or with FD2 (fmmed.asm)
        ; the size of the RAM (the shim is the last 18KB: the end of the RAM = CS + 480h paragraphs) limits the configuration:
        ;   up to 256KB   no text VRAM (0)           below 768KB (C000h)  no B800h screen: 2 -> 1
        ;   from about 1MB (F000h)  the XT style may move the DOS above the screen (the high DOS: [vhi], 0040:00F2h for IO.SYS)
        mov     ax, cs
        add     ax, 480h
        cmp     ax, 4000h
        ja      lim1
        mov     byte [vcfg], 0
        jmp     short limx
lim1:   cmp     ax, 0C000h
        jae     lim2
        cmp     byte [vcfg], 2
        jne     limx
        mov     byte [vcfg], 1
        jmp     short limx
lim2:   cmp     byte [vcfg], 2
        jne     limx
        cmp     ax, 0F000h
        jb      limx
        mov     byte [vhi], 1
        mov     word [es:4F2h], 1       ; for IO.SYS: the DOS goes above the screen memory
limx:   call    calcmem                 ; the memory size for the configuration
        mov     [es:413h], ax
        call    s_boot                  ; the FM mode routine into the sub CPU (any configuration can switch to the FM mode)
        STEP    'K', kok
        STEP    'S', sok
        cmp     byte [kok], 0
        je      .nhd
        call    hd_init                 ; the hard disks (fmhdinit.asm: s_boot has read it)
.nhd:   STEP    'H', h_n
        setvec  10h, int10w             ; the configuration 0 (no text VRAM): the simple INT 10h
        mov     ah, 0Ah                 ; the default mode: the wide configuration: the FM mode with Shift-JIS
        cmp     byte [vcfg], 0
        je      wmode
        call    v_init
        STEP    'i'
        setvec  10h, int10
        mov     ah, 3                   ; the text VRAM: AX (Shift-JIS) by default, DOSV in the configuration 1
        cmp     byte [vcfg], 1
        jne     wmode
        mov     ah, 7
wmode:  mov     al, [vinit]
        cmp     al, 0FFh
        jne     vmode0
        mov     al, ah
vmode0: or      al, [vbs]
        STEP    'j'
        call    m_set                   ; the text mode of CONFIG.SYS (AX: the routine for the kanji goes into the sub CPU now)
        STEP    'k'
        cmp     byte [vcfg], 2
        jne     novram
        call    ems_init
novram:
%else
%ifdef VRAM_IBM
        call    v_init
%ifdef EMS
        call    ems_init
%endif
%endif
        setvec  10h, int10
%endif
%ifdef CON_SERIAL
        mov     dx, SIOC                ; USART channel 0: reset, 8N1, enable
        mov     al, 42h
        out     dx, al
        mov     al, 4Eh
        out     dx, al
        mov     al, 27h
        out     dx, al
%endif
%ifndef NOTIMER
        ; the clock tick: the 8259 (IR0 = the PTM) at vectors 08h-0Fh as on a PC, the PTM timer 2
        mov     al, 1Bh                 ; ICW1: level, single, ICW4 (ICW1 and ICW4 as the boot ROM sets them)
        out     0, al
        mov     al, 08h                 ; ICW2: the vector base
        out     1, al
        mov     al, 09h                 ; ICW4: buffered, 8086 mode
        out     1, al
tmron:  mov     al, 0FEh                ; only IR0
        out     1, al
        mov     dx, 0FD39h
        mov     al, 01h                 ; CR2 bit 0: the address FD38h is CR1
        out     dx, al
        mov     dx, 0FD38h
        xor     al, al                  ; CR1 = 0: the timers run
        out     dx, al
        mov     dx, 0FD39h
        mov     al, 40h                 ; CR2: IRQ on, continuous, internal clock
        out     dx, al
        mov     dx, 0FD3Ch
        mov     al, PTMCNT >> 8
        out     dx, al
        inc     dx
        mov     al, PTMCNT & 0FFh       ; (loading the low byte starts the timer)
        out     dx, al
        mov     dx, 0FD39h              ; drop a stale request
        in      al, dx
        mov     dx, 0FD3Ch
        in      al, dx
        inc     dx
        in      al, dx
        mov     dx, 0FD02h              ; IRQ mask: the PTM
        mov     al, 10h
        out     dx, al
%endif
        STEP    'l'
        mov     si, banner
        call    puts
        STEP    'm'
%ifdef CON_SUB
        cmp     byte [kok], 0
        je      nokey
        call    k_init
nokey:
%endif
%ifdef SELFTEST
        mov     al, 'S'
        call    con_out
        xor     ax, ax
        int     13h
        mov     al, 'k'
        call    con_out
        xor     ax, ax
        mov     es, ax
        mov     ax, 0201h
        mov     bx, 500h
        mov     cx, 4
        mov     dx, 100h
        int     13h
        mov     al, 'l'
        call    con_out
        mov     al, ah
        call    trh8
        mov     al, [es:500h]
        call    con_out
        mov     al, [es:501h]
        call    con_out
.st:    hlt
        jmp     .st
%endif
        STEP    'N', m_med
        ; continue with the MS-DOS boot sector that fmboot.asm left at 0000:7E00
        xor     ax, ax
        mov     ds, ax
        mov     es, ax
        mov     si, 7E00h
        mov     di, 7C00h
        mov     cx, 256
        rep     movsw
%ifdef TRACE
        push    cs
        pop     ds
        mov     ax, [es:7C00h]
        call    trhex
        mov     ax, [es:7C3Eh]
        call    trhex
        mov     al, 'J'
        call    con_out
%endif
        xor     dx, dx                  ; DL = the boot drive
%ifdef UNIFIED
        mov     dl, [cs:bootu]
%endif
        jmp     0:7C00h

itab:   dw      41Ah, 1Eh, 41Ch, 1Eh, 480h, 1Eh, 482h, 3Eh      ; keyboard buffer head/tail/start/end (the shim keeps its own key queue)
        dw      449h, 3, 44Ah, 80, 44Ch, 4000, 460h, 000Fh      ; video: mode 3, 80 columns, page size 4000, cursor 000Fh (the sub ROM: a blinking
        dw      463h, 3D4h, 484h, 24, 485h, 16                  ; block, R10 = 40h, R11 = 0Fh; INT 10h AH=01h), CRTC port 3D4h, 25 rows, 16 line cells
        dw      11h * 4, int11, 12h * 4, int12, 13h * 4, int13, 14h * 4, int14, 15h * 4, int15, 16h * 4, int16
        dw      17h * 4, int17, 19h * 4, int19, 1Ah * 4, int1a, 1Eh * 4, dtable
%ifndef NOTIMER
        dw      08h * 4, int08
%endif
ITABN   equ     ($ - itab) / 4

dummy:  iret
%ifdef TRC2ON
stubs:
%assign vn 0
%rep 32
        mov     al, vn                  ; INT vn: show it
        jmp     dummyv
%assign vn vn + 1
%endrep
dummyv: push    ds
        push    ax
        push    cs
        pop     ds
        mov     al, 'V'
        call    con_out
        pop     ax
        push    ax
        call    trh8
        pop     ax
        pop     ds
        iret
%endif
%ifdef TRACE
int0:   pop     ax                      ; divide error: show where
        pop     bx
        push    cs
        pop     ds
        mov     al, 'D'
        call    con_out
        mov     ax, bx
        call    trhex
        pop     ax
        call    trhex
.h:      hlt
        jmp     .h
%endif

; ------------------------------------------------------------------ console
; print the 0-terminated string at DS:SI
puts:   lodsb
        or      al, al
        jz      .e
        call    con_out
        jmp     puts
.e:     ret

%ifdef CON_SERIAL
; Initialize the USART on the first use whatever DSR is (a real cable may not drive DSR), and again each time DSR
; comes up (the emulator ignores the commands while no terminal window is open).  00h x 3 then 42h (reset, DTR kept: Fm11.exe closes
; its terminal window when DTR drops) resets the 8251
; from any state (a mode byte expected or not).  Registers kept.
sioinit:
        push    ax
        push    dx
        mov     dx, SIOC
        in      al, dx
        and     al, 80h
        mov     ah, [v_sinit]           ; bit 7: DSR the last time, bit 0: initialized once
        or      al, 1
        mov     [v_sinit], al
        test    ah, 1
        jz      .go
        not     ah
        and     al, ah
        test    al, 80h                 ; DSR came up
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
%endif

; output the character AL on the console (registers kept), CR and LF as they are, BEL ignored
con_out:
        cmp     al, 7
        je      .r
        push    ax
        push    bx
        push    cx
        push    dx
        push    si
        mov     bl, al
%ifdef SIOCON
%ifdef UNIFIED
        cmp     byte [vser], 0
        je      .x                      ; the RS-232C is not the console (it is the AUX of the DOS)
%endif
        call    sioinit
        mov     dx, SIOC
%ifdef CON_SUB
%ifdef UNIFIED
        cmp     byte [vser], 0
        jne     .sx                     ; the RS-232C is the console (REM FM11=... SERIAL): send even if DSR is low
%endif
        in      al, dx                  ; with the sub CPU screen as well: no terminal connected (DSR low), no wait
        test    al, 80h
        jz      .x
.sx:
%endif
        mov     cx, 0FFFFh
.t:     in      al, dx
        test    al, 1                   ; transmitter ready
        jnz     .s
        loop    .t
        jmp     short .x
.s:     mov     dx, SIOD
        mov     al, bl
        out     dx, al
.x:
%endif
%ifdef UNIFIED
        mov     al, bl
        cmp     byte [cs:vdir], 0
        je      .nd
        call    s_put                   ; the FM mode (src/fmcon.asm)
        jmp     short .cdone
.nd:    cmp     byte [vcfg], 0
        je      .cpu
        call    v_tty
        jmp     short .cdone
.cpu:   mov     [putcmd + 2], bl        ; PUT, 1 character
        mov     si, putcmd
        mov     cx, 3
        call    subcmd
.cdone:
%else
%ifdef VRAM_IBM
        mov     al, bl
        call    v_tty
%else
%ifdef CON_SUB
        mov     [putcmd + 2], bl        ; PUT, 1 character
        mov     si, putcmd
        mov     cx, 3
        call    subcmd
%endif
%endif
%endif
        pop     si
        pop     dx
        pop     cx
        pop     bx
        pop     ax
.r:     ret

; ------------------------------------------------------------------ sub CPU
; wait until bit 7 of the control register equals AH (0: sub CPU idle, 80h: halted); CF = time-out
subwait:
        push    bx
        push    cx
        push    dx
        mov     dx, SUBCTL
        mov     bx, 16
.o:     xor     cx, cx
.i:     in      al, dx
        and     al, 80h
        cmp     al, ah
        je      .ok
        loop    .i
        dec     bx
        jnz     .o
        stc
        jmp     short .r
.ok:    clc
.r:     pop     dx
        pop     cx
        pop     bx
        ret

; halt the sub CPU (it is not busy first); CF = no answer
subhalt:
%ifdef SUBDELAY
        push    cx
        mov     cx, SUBDELAY
.dl:    loop    .dl
        pop     cx
%endif
        xor     ah, ah
        call    subwait
        jc      .r
        mov     dx, SUBCTL
        mov     al, 82h                 ; (the 8088 boot ROM writes 82h and 02h: bit 1 stays set)
        out     dx, al
        mov     ah, 80h
        call    subwait
.r:     ret

; send the command of CX bytes at DS:SI; the sub CPU runs it when it is released
subcmd: inc     byte [cs:subbusy]
        call    subcmd_in
        dec     byte [cs:subbusy]
        ret
subcmd_in: push ax
        push    dx
        call    subhalt
        jc      .rel
        mov     dx, SHRAM
        xor     al, al
        out     dx, al
        inc     dx
        out     dx, al
        inc     dx
        shr     cx, 1                   ; two bytes per round
        jnc     .w
        lodsb
        out     dx, al
        inc     dx
.w:     jcxz    .ok
.c:     lodsw
        out     dx, al
        inc     dx
        mov     al, ah
        out     dx, al
        inc     dx
        loop    .c
.ok:    clc
.rel:   mov     dx, SUBCTL
        mov     al, 2                   ; (MOV: CF = no answer goes back to the caller)
        out     dx, al
        pop     dx
        pop     ax
        ret

%ifdef CON_SUB
; ask the sub CPU for a key: AL = key, CF set if there is none
subkey: inc     byte [cs:subbusy]
        call    subkey_in
        dec     byte [cs:subbusy]
        ret
subkey_in: push bx
        push    dx
        push    si
        push    cx
        mov     si, inkcmd
        mov     cx, 3
        call    subcmd                  ; INKEY, no wait
        call    subhalt                 ; wait for the result
        jc      .no
        mov     dx, SHRAM + 4
        in      al, dx                  ; flag
        mov     bl, al
        dec     dx
        in      al, dx                  ; key
        mov     bh, al
        mov     dx, SHRAM               ; acknowledge, and make what stays in the shared RAM a PUT of 0 characters
        mov     al, 80h
        out     dx, al
        mov     dx, SHRAM + 2
        mov     al, 3
        out     dx, al
        inc     dx
        xor     al, al
        out     dx, al
        mov     dx, SUBCTL
        mov     al, 2
        out     dx, al
        or      bl, bl
        jz      .no
        mov     al, bh
        clc
        jmp     short .r
.no:    mov     dx, SUBCTL
        mov     al, 2
        out     dx, al
        stc
.r:     pop     cx
        pop     si
        pop     dx
        pop     bx
        ret
%endif

; ------------------------------------------------------------------ keyboard
%ifdef KEYDUMP
kdump:  push    ax
        push    cx
        mov     ah, al
        mov     al, '['
        call    con_out
        mov     al, ah
        mov     cl, 4
        shr     al, cl
        call    .d
        mov     al, ah
        and     al, 0Fh
        call    .d
        mov     al, ']'
        call    con_out
        pop     cx
        pop     ax
        ret
.d:     add     al, '0'
        cmp     al, '9'
        jbe     .o
        add     al, 7
.o:     jmp     con_out
%endif
; get a key into AL if there is one: CF set if none.  The key stays in kbchar until INT 16h AH=0 takes it.
getkey: cmp     byte [kbvalid], 0
        jne     .have
%ifdef SIOCON
%ifdef UNIFIED
        cmp     byte [vser], 0
        je      .nos                    ; the RS-232C is not the keyboard
%endif
        call    sioinit
        mov     dx, SIOC
        in      al, dx
        test    al, 2                   ; received
        jnz     .rx
        cmp     byte [kbpendv], 0
        je      .nos
        mov     al, [kbpend]            ; the byte after a lone ESC
        mov     byte [kbpendv], 0
        mov     byte [kbscan], 0
        jmp     short .got
.rx:
        mov     dx, SIOD
        in      al, dx
        and     al, 7Fh
        mov     byte [kbscan], 0
        cmp     al, 1Bh                 ; ESC [ A ...: cursor and function keys of a terminal
        jne     .got
        call    escseq
        jmp     short .k
.nos:
%endif
%ifdef CON_SUB
        cmp     byte [kok], 0
        je      .raw
        call    k_key
        jc      .none
        jmp     short .k
.raw:   call    subkey
        jc      .none
        mov     byte [kbscan], 0
        jmp     short .k
%else
        jmp     short .none
%endif
.got:   cmp     al, 7Fh                 ; DEL -> backspace
        jne     .k
        mov     al, 8
.k:     mov     [kbchar], al
%ifdef VRAM_IBM
        mov     byte [vidle], 0         ; a key: the screen is about to change
        mov     byte [vwait], 1
%endif
        mov     byte [kbvalid], 1
.have:  mov     al, [kbchar]
        clc
        ret
.none:  stc
        ret

%ifdef SIOCON
; one received byte within a short time: AL, CF clear; CF set if none comes
rxget:  push    cx
        push    dx
        mov     dx, SIOC
        mov     cx, 8000
.w:     in      al, dx
        test    al, 2
        jnz     .g
        loop    .w
        stc
        jmp     short .r
.g:     mov     dx, SIOD
        in      al, dx
        and     al, 7Fh
.r:     pop     dx
        pop     cx
        ret

; AL = ESC was received: look for the rest of a terminal key sequence (ESC [ A, ESC [ 3 ~, ESC O P ...).  A key: AL = 0 and
; kbscan = its PC scan code; otherwise AL = ESC (the byte after it is kept in kbpend).
escseq: call    rxget
        jc      .lone
        cmp     al, '['
        je      .csi
        cmp     al, 'O'
        je      .ss3
        mov     [kbpend], al
        mov     byte [kbpendv], 1
.lone:  mov     al, 1Bh
        ret
.ss3:   call    rxget
        jc      .lone
        mov     ah, al
        xor     al, al
        jmp     short .look
.csi:   call    rxget
        jc      .lone
        mov     ah, al
        xor     al, al
        cmp     ah, '0'
        jb      .look
        cmp     ah, '9'
        ja      .look
        call    rxget
        jc      .lone
        cmp     al, '~'
        je      .t0
        mov     bl, al                  ; two digits: the '~' follows
        call    rxget
        mov     al, bl
        jmp     short .look
.t0:    xor     al, al
.look:  mov     bx, csitab
        mov     cx, CSIN
.f:     cmp     ax, [bx]
        je      .hit
        add     bx, 3
        loop    .f
        jmp     short .lone
.hit:   mov     al, [bx + 2]
        mov     [kbscan], al
        xor     al, al
        ret

; key sequence (first byte * 256 + second byte, 0 if none) -> PC scan code
csitab: dw      'A' << 8
        db      48h
        dw      'B' << 8
        db      50h
        dw      'C' << 8
        db      4Dh
        dw      'D' << 8
        db      4Bh
        dw      'H' << 8
        db      47h
        dw      'F' << 8
        db      4Fh
        dw      '1' << 8
        db      47h
        dw      '4' << 8
        db      4Fh
        dw      '2' << 8
        db      52h
        dw      '3' << 8
        db      53h
        dw      '5' << 8
        db      49h
        dw      '6' << 8
        db      51h
        dw      'P' << 8
        db      3Bh
        dw      'Q' << 8
        db      3Ch
        dw      'R' << 8
        db      3Dh
        dw      'S' << 8
        db      3Eh
        dw      ('1' << 8) | '5'
        db      3Fh
        dw      ('1' << 8) | '7'
        db      40h
        dw      ('1' << 8) | '8'
        db      41h
        dw      ('1' << 8) | '9'
        db      42h
        dw      ('2' << 8) | '0'
        db      43h
        dw      ('2' << 8) | '1'
        db      44h
CSIN    equ     21
%endif
int16:  TRC2    'k'
        sti
%ifdef UNIFIED
        cmp     byte [cs:vdir], 0
        je      .nd
        call    s_sync                  ; the FM mode: what was written shows before a key is read
.nd:
%endif
        push    ds
        push    bx
        push    cx
        push    dx
        push    si
        mov     bx, cs
        mov     ds, bx
        cmp     ah, 1
        je      .peek
        cmp     ah, 11h
        je      .peek
        or      ah, ah
        jz      .read
        cmp     ah, 10h
        je      .read
        cmp     byte [kok], 0
        je      .out
        call    k_fn
        jmp     short .out
.read:  call    getkey
        jc      .read
        mov     byte [kbvalid], 0
        mov     ah, [kbscan]
        jmp     short .out
.peek: call    getkey
        jc      .nokey
        mov     ah, [kbscan]
        test    sp, sp                  ; ZF = 0: a key
        jmp     short .out
.nokey: xor     ax, ax                  ; ZF = 1: none
.out:   pop     si
        pop     dx
        pop     cx
        pop     bx
        pop     ds
        retf    2

; ------------------------------------------------------------------ video, equipment, memory, misc
%ifdef HAVE_W10
%ifdef UNIFIED
int10w: cmp     byte [cs:vdir], 0
        je      int10x
        jmp     s_int10                 ; the FM mode: AH=02h, 03h, 0F6h (src/fmcon.asm), the rest here
int10x: cmp     ah, 0F4h                ; FM11MODE: the text mode
        jne     .nm4
        mov     al, [cs:vmode]
        iret
.nm4:   cmp     ah, 0F5h                ; AH=0F5h: AL = the configuration (0 wide, 1 wide + DOS/V VRAM, 2 XT)
        jne     .nm5
        mov     al, [cs:vcfg]
        iret
.nm5:   cmp     ah, 0F3h
        jne     .nm3
        call    m_set                   ; the FM mode only (src/fmcon.asm)
        iret
.nm3:   cmp     ah, 0F0h
%else
int10:  cmp     ah, 0F0h
%endif
%ifdef CON_SUB
        je      rawput
%endif
        cmp     ah, 0Fh                 ; the wide-memory variant has no screen memory: the answers a program needs
        jne     .m0f
        mov     ax, 5003h               ; 80 columns, mode 3
        xor     bh, bh
        iret
.m0f:   cmp     ah, 03h
        jne     .m03
        xor     dx, dx                 ; cursor position unknown (the sub CPU keeps it)
        mov     cx, 0607h
        xor     ax, ax
        iret
.m03:   cmp     ah, 0Eh
        jne     .o
        push    ds
        push    ax
        mov     ax, cs
        mov     ds, ax
        pop     ax
        call    con_out
        pop     ds
.o:     iret
%endif

%ifdef CON_SUB
; INT 10h AH=0F0h (FM-11 extension): ES:BX = bytes, CX = count.  The bytes go to the sub CPU text screen as they are
; (no BEL/TAB handling, control codes and the SBA/SF sequences intact), 100 per PUT command; the blocks after the first are
; marked "continued" (shared RAM byte 0 = 80h) so a sequence may be cut at a block boundary.  All registers kept.
rawput_near:
        inc     byte [cs:subbusy]
        push    bx
        push    cx
        push    dx
        push    si
        push    bp
        push    ds
        push    es
        pop     ds
        mov     si, bx
        xor     bp, bp                  ; first block: not continued
.ch:    jcxz    .dn
        mov     bx, cx
        cmp     bx, 100
        jbe     .l
        mov     bx, 100
.l:     push    cx
        call    subhalt
        pop     cx
        jc      .dn
        mov     dx, SHRAM
        mov     ax, bp
        out     dx, al                  ; +0 continued flag
        inc     dx
        xor     al, al
        out     dx, al                  ; +1
        inc     dx
        mov     al, 3
        out     dx, al                  ; +2 PUT
        inc     dx
        mov     al, bl
        out     dx, al                  ; +3 count
        inc     dx
        sub     cx, bx
        push    cx
        mov     cx, bx
.d:     lodsb
        out     dx, al
        inc     dx
        loop    .d
        pop     cx
        mov     dx, SUBCTL
        mov     al, 2
        out     dx, al                  ; let the sub CPU run the command
        mov     bp, 80h
        jmp     .ch
.dn:    pop     ds
        pop     bp
        pop     si
        pop     dx
        pop     cx
        pop     bx
        dec     byte [cs:subbusy]
        ret
rawput: call    rawput_near
        iret
%endif


%ifdef VRAM_IBM
%include "src/fmvram.asm"
%ifdef EMS
%include "src/fmems.asm"
%endif
%endif

int11:  TRC2    'a'
%ifdef UNIFIED
        mov     ax, [cs:eqw]            ; fmmed.asm eq2d: 00C1h (4 floppies) or 0041h (2: no 2D FDC)
%else
        mov     ax, 0C1h                ; floppy drives: bit 0, four of them: bits 7-6 = 3
%endif
        iret

int12:  TRC2    'b'
        mov     ax, [cs:memkb]
        iret

int15:  TRC2    'e'
        cmp     ah, 0C0h                ; system configuration: a PC (model FFh), so that the DOS takes no AT paths
        jne     .no
        push    cs
        pop     es
        mov     bx, cfgtab
        xor     ah, ah
        clc
        retf    2
.no:   mov     ah, 86h                 ; not supported
        stc
        retf    2

int17:  TRC2    'f'
        mov     ah, 1                   ; no printer: time-out
        iret

int19:  TRC2    'i'
        jmp     0FFFFh:0                ; the reset entry: boot again

int14:  TRC2    'c'
        push    ds
        push    cx
        push    ax
        mov     cx, cs
        mov     ds, cx
        pop     ax
        or      dx, dx
        jnz     .none
        cmp     ah, 3
        ja      .none
%ifdef CON_SERIAL
%ifdef SERCON
        cmp     byte [vser], 0
        jne     .none                   ; the RS-232C is the console: no AUX for the DOS
%endif
        call    sioinit
        cmp     ah, 1
        je      .snd
        cmp     ah, 2
        je      .rcv
        mov     ah, 0                   ; init, status
        push    dx
        mov     dx, SIOC
        in      al, dx
        pop     dx
        mov     ah, 20h                 ; transmitter empty
        test    al, 2
        jz      .st
        or      ah, 1                   ; data ready
.st:    mov     al, 0B0h                ; DSR, CTS, DCD
        jmp     short .o
.snd:   push    dx
        push    ax
        mov     dx, SIOC
        xor     cx, cx
.w:     in      al, dx
        test    al, 1
        jnz     .ok
        loop    .w
        pop     ax
        pop     dx
        mov     ah, 80h
        jmp     short .o
.ok:    pop     ax
        mov     dx, SIOD
        out     dx, al
        pop     dx
        xor     ah, ah
        jmp     short .o
.rcv:   push    dx
        mov     dx, SIOC
        xor     cx, cx
.r:     in      al, dx
        test    al, 2
        jnz     .rok
        loop    .r
        pop     dx
        mov     ah, 80h
        jmp     short .o
.rok:   mov     dx, SIOD
        in      al, dx
        pop     dx
        xor     ah, ah
        jmp     short .o
%endif
.none:  mov     ah, 80h                 ; no such port: time-out
.o:     pop     cx
        pop     ds
        iret

%ifndef NOTIMER
int08:  push    ds                      ; the tick: counts for INT 1Ah, calls INT 1Ch
        push    ax
        push    dx
        mov     ax, cs
        mov     ds, ax
        mov     dx, 0FD39h              ; status: clears the request
        in      al, dx
        mov     dx, 0FD3Ch              ; counter: clears the timer flag
        in      al, dx
        inc     dx
        in      al, dx
        add     word [ticklo], 1
        adc     word [tickhi], 0
        cmp     word [tickhi], 18h      ; a day: 1800B0h ticks
        jb      .c
        cmp     word [ticklo], 0B0h
        jb      .c
        mov     word [tickhi], 0
        mov     word [ticklo], 0
        mov     byte [midnite], 1
.c:      push    es
        mov     dx, 40h
        mov     es, dx
        mov     dx, [ticklo]
        mov     [es:6Ch], dx            ; 0040:006C = the tick count (as the IBM BIOS)
        mov     dx, [tickhi]
        mov     [es:6Eh], dx
        pop     es
        int     1Ch
        mov     al, 20h                 ; end of interrupt
        out     0, al
%ifdef UNIFIED
        cmp     byte [kok], 0
        je      .nb
        call    k_brk                   ; src/fmkey.asm: the BREAK key
.nb:    call    tickfl                  ; src/fmcon.asm: the screen (not while FMDW.SYS sets 0040:00F4h)
%else
%ifdef VRAM_IBM
        call    v_flush
%endif
%endif
        pop     dx
        pop     ax
        pop     ds
        iret
%endif

int1a:  TRC2    't'
        push    ds
        push    ax
        mov     ax, cs
        mov     ds, ax
        pop     ax
        or      ah, ah
        jz      .get
        cmp     ah, 1
        je      .set
        pop     ds                      ; no real time clock
        xor     cx, cx
        xor     dx, dx
        stc
        retf    2
.get:
%ifdef NOTIMER
        add     word [ticklo], 1        ; no timer interrupt: every look at the clock is a tick
        adc     word [tickhi], 0
%endif
        cli
        mov     dx, [ticklo]
        mov     cx, [tickhi]
        mov     al, [midnite]
        mov     byte [midnite], 0
        sti
        pop     ds
        iret
.set:   mov     [tickhi], cx
        mov     [ticklo], dx
        pop     ds
        iret

; ------------------------------------------------------------------ disk
; INT 13h.  Logical sector LBA = (cylinder * 2 + head) * 13 + sector - 1 is a 512-byte piece of the disk, which is
; one linear byte stream; phys / fmmed.asm turn it into the sectors of the kind of the medium.
; the unified shim: the rest (src/fmcon.asm and src/fmmed.asm, up to 2560 bytes) is read by fmboot.asm to CS:TAIL (the last track of the boot disk)

; the memory size in KB for the DOS (the configuration [vcfg]) -> [memkb], AX; DS = CS
calcmem:
        mov     ax, cs
        mov     cl, 6
        shr     ax, cl                  ; the memory size in KB: the segment of the shim / 64
%ifdef UNIFIED
        cmp     byte [vcfg], 1
        jb      vmk                     ; 0: the wide memory, the DOS owns all the RAM below the shim
        jne     vxt
        sub     ax, 4                   ; 1: wide + DOS/V text VRAM: the last 4KB below the shim hold the VRAM (v_init: segment = CS - 0FAh)
        jmp     short vmk
vxt:    mov     bx, VRAMTOP             ; 2: the XT style: the DOS memory ends at VRAMTOP KB: 640 (A000h) or up to 736 (B800h = the screen)
        cmp     byte [vhi], 0
        je      vxt1
        mov     bx, 736                 ; with the high DOS (IO.SYS moves it above the screen) the programs get the memory up to the screen
vxt1:   cmp     ax, bx
        jbe     vmk
        mov     ax, bx
vmk:
%else
%ifdef VRAM_IBM
        cmp     ax, VRAMTOP             ; the DOS memory ends at VRAMTOP KB: 640 (A000h) or up to 736 (B800h = the screen)
        jbe     vmk
        mov     ax, VRAMTOP
vmk:
%endif
%endif
        mov     [memkb], ax
        ret


%ifdef UNIFIED
; ---- the configuration from CONFIG.SYS of the boot disk (FAT12, the first sector of the file only: put the line at the top):
;      REM FM11=WIDE   (0)  the wide memory, no text VRAM (PUT console)
;      REM FM11=DOSV   (1)  the wide memory + the DOS/V text VRAM just below the shim (the text mode DOSV by default)
;      REM FM11=XT     (2)  the XT style: the text VRAM at B800h (AX, DOS/V API), the DOS memory up to VRAMTOP (the text mode AX by default)
; (a REM line: the DOS ignores it).  Without the line the configuration of the build (DEFCFG) stays.
CFGBUF  equ     2D40h                  ; a scratch buffer of 1.5KB in the shim segment (PREV: used only after the init)
cfgparse:
        push    ax
        push    bx
        push    cx
        push    dx
        push    si
        push    di
        push    es
        xor     ax, ax
        mov     es, ax
        mov     bx, 7E00h               ; the DOS boot sector (loaded by fmboot): the BPB
        mov     ax, [es:bx + 0Bh]
        mov     [cb_bps], ax
        mov     al, [es:bx + 0Dh]
        xor     ah, ah
        mov     [cb_spc], ax
        mov     ax, [es:bx + 18h]
        mov     [cb_spt], ax
        mov     ax, [es:bx + 1Ah]
        mov     [cb_hds], ax
        mov     ax, [es:bx + 16h]
        mov     cl, [es:bx + 10h]
        xor     ch, ch
        mul     cx
        add     ax, [es:bx + 0Eh]       ; the first sector of the root directory
        add     ax, [es:bx + 1Ch]       ; (the hard disk: the sectors before the volume)
        mov     [cb_root], ax
        mov     ax, [es:bx + 11h]
        mov     cl, 5
        shl     ax, cl                  ; entries * 32
        xor     dx, dx
        div     word [cb_bps]
        mov     [cb_rsec], ax           ; sectors of the root directory
        add     ax, [cb_root]
        mov     [cb_data], ax           ; the first sector of the data area
        mov     ax, cs
        mov     es, ax
        xor     bp, bp                  ; the root sector number
.rs:    cmp     bp, [cb_rsec]
        jae     .x
        mov     ax, [cb_root]
        add     ax, bp
        call    cb_read
        jc      .x
        xor     di, di
.ent:   cmp     di, [cb_bps]
        jae     .nx
        cmp     byte [CFGBUF + di], 0
        je      .x                      ; the end of the directory: no CONFIG.SYS
        mov     si, cb_name
        mov     cx, 11
        mov     bx, di
.cmp:   mov     al, [CFGBUF + bx]
        cmp     al, [si]
        jne     .no
        inc     bx
        inc     si
        loop    .cmp
        jmp     short .found
.no:    add     di, 32
        jmp     .ent
.nx:    inc     bp
        jmp     .rs
.found: mov     ax, [CFGBUF + di + 1Ah] ; the first cluster
        sub     ax, 2
        mul     word [cb_spc]
        add     ax, [cb_data]
        mov     cx, [CFGBUF + di + 1Ch] ; the size
        mov     [cb_size], cx
        call    cb_read
        jc      .x
        mov     cx, [cb_size]
        cmp     cx, [cb_bps]
        jbe     .sz
        mov     cx, [cb_bps]
.sz:    mov     si, CFGBUF
        sub     cx, 5
        jbe     .x
.ft:    mov     al, [si]
        and     al, 0DFh
        cmp     al, 'F'
        jne     .nf
        mov     al, [si + 1]
        and     al, 0DFh
        cmp     al, 'M'
        jne     .nf
        cmp     word [si + 2], '11'     ; '1','1' (little endian: 31h 31h)
        jne     .nf
        cmp     byte [si + 4], '='
        jne     .nf
        cmp     si, CFGBUF + 4          ; only "REM FM11=" at the start of a line ("REM REM FM11=..." is switched off)
        je      .lh
        cmp     byte [si - 5], 0Ah
        jne     .nf
.lh:    mov     di, si
        add     di, 5
.sp:    mov     al, [di]
        cmp     al, ' '
        jne     .val
        inc     di
        jmp     .sp
.val:   mov     ah, al
        and     al, 0DFh
        cmp     al, 'W'
        je      .c0
        cmp     al, 'D'
        je      .c1
        cmp     al, 'X'
        je      .c2
        mov     al, ah
        cmp     al, '0'
        je      .c0
        cmp     al, '1'
        je      .c1
        cmp     al, '2'
        je      .c2
        mov     byte [vcfg], 0          ; no XT, DOSV or WIDE: the wide memory, and this word is one of the words below
        jmp     short .tw
.c0:    mov     byte [vcfg], 0
        jmp     short .mo
.c1:    mov     byte [vcfg], 1
        jmp     short .mo
.c2:    mov     byte [vcfg], 2
.mo:    mov     al, [di]                ; the next word of the line: the text mode (RAW | 437 | SJIS | AX | DOSV or 0-7), FM, EX | BS, FD2
        cmp     al, ' '
        je      .tk
        cmp     al, 0Dh
        jbe     .x                      ; the end of the line (0, 0Ah, 0Dh)
        inc     di
        jmp     .mo
.tk:    inc     di
        cmp     byte [di], ' '
        je      .tk
.tw:    mov     al, [di]
        cmp     al, 0Dh
        jbe     .x
        mov     ah, al
        and     al, 0DFh
%ifdef SERCON
        cmp     al, 'S'
        jne     .tm
        test    byte [di + 1], 1
        jz      .tm                     ; SJIS (J: bit 0 clear, E of SERIAL: set)
        mov     byte [vser], 1          ; SERIAL: the keyboard and the screen on the RS-232C (the DOS has no AUX then)
        jmp     .mo
%endif
.tm:    mov     bl, 0
        cmp     al, 'R'
        je      .mset
        mov     bl, 1
        cmp     al, 'C'
        je      .mset
        mov     bl, 2
        cmp     al, 'S'
        je      .mset
        mov     bl, 3
        cmp     al, 'A'
        jne     .td
        test    byte [di + 1], 10h
        jnz     .mset                   ; AX (X: bit 4 set)
        cmp     byte [di + 2], '2'      ; AD2 = BS, AD = EX (D: clear)
        jne     .ex
.bs:    mov     byte [vbs], 10h         ; BS: the Shift-JIS text by the sub ROM (FM-11BS / AD2 and later), EX: by the shim
        jmp     .mo
.ex:    mov     byte [vbs], 0
        jmp     .mo
.td:    cmp     al, 'B'
        je      .bs
        cmp     al, 'E'
        je      .ex
        mov     bl, 7
        cmp     al, 'D'
        je      .mset
        mov     bl, 0Ah
        cmp     al, 'F'
        jne     .tn
        test    byte [di + 1], 8
        jnz     .mset                   ; FM: the FM mode (no text VRAM) with Shift-JIS (M: bit 3 set)
        mov     byte [eqw], 41h         ; FD2: the 2 drives of the boot FDC only (eq2d), the DriveWire disk is C:
        jmp     .mo
.tn:    mov     bl, ah
        sub     bl, '0'
        cmp     bl, 9
        ja      .mo
        cmp     ah, '4'
        jne     .mset
        mov     bl, 1                   ; 437
.mset:  mov     [vinit], bl
        jmp     .mo
.nf:    inc     si
        dec     cx
        jz      .x
        jmp     .ft
.x:     pop     es
        pop     di
        pop     si
        pop     dx
        pop     cx
        pop     bx
        pop     ax
        ret
; AX = the logical sector -> CFGBUF (INT 13h AH=2 of the shim); CF = error
cb_read:
        xor     dx, dx
        mov     cx, [cb_spt]
        mov     bx, [cb_hds]
        push    ax
        mov     ax, cx
        mul     bx                      ; sectors per cylinder
        mov     si, ax
        pop     ax
        div     si                      ; AX = the cylinder, DX = the rest
        mov     bx, ax
        mov     ax, dx
        xor     dx, dx
        div     cx                      ; AX = the head, DX = the sector - 1
        mov     dh, al
        inc     dl
        mov     cl, dl
        mov     ch, bl
        mov     dl, [bootu]
        mov     bx, CFGBUF
        mov     ax, 0201h
        push    cs
        pop     es
        int     13h
        ret
cb_name: db     'CONFIG  SYS'
cb_bps: dw      0
cb_spc: dw      0
cb_spt: dw      0
cb_hds: dw      0
cb_root: dw     0
cb_rsec: dw     0
cb_data: dw     0
cb_size: dw     0
cb_end:
%endif

int13:  sti
        push    ds
        push    ax
        mov     ax, cs
        mov     ds, ax
        pop     ax
%ifdef TRACE
        push    ax
        mov     al, 'h'
        call    con_out
        pop     ax
        push    ax
        mov     al, ah
        call    trh8
        pop     ax
%endif
        TRC     'm'
        cmp     ah, 2
        je      rw
        cmp     ah, 3
        je      rw
        cmp     ah, 1
        je      .stat
%ifdef UNIFIED
        or      ah, ah
        jnz     .nrs
        mov     word [m_med], 0FFFFh    ; reset: the kind of the medium is found again at the next access
        mov     byte [c_drv], 0FFh
.nrs:
%endif
        cmp     ah, 5
        jb      .ok                     ; reset, verify: ok
        jne     .n5
        mov     ah, 0Ch                 ; format a track: not done here (FORMAT.EXE formats); DISKCOPY stops instead of writing another layout
        jmp     short .err
.n5:
        cmp     ah, 8
        je      .params
        cmp     ah, 15h
        je      .dasd
        cmp     ah, 16h
        je      .ok                     ; (no change line: not asked, see AH=15h)
        cmp     ah, 17h
        je      .ok                     ; set the disk type (FORMAT)
        cmp     ah, 18h
        je      .mtype                  ; set the media type (FORMAT)
        mov     ah, 1                   ; invalid function
        jmp     short .err
.stat:  mov     ah, [laststat]
        jmp     short .ret
.ok:    xor     ah, ah
.good:  TRC     'g'
        mov     [laststat], ah
        pop     ds
        clc
        retf    2
.err:
%ifdef TRC2ON
        push    ax
        mov     al, 'E'
        call    con_out
        pop     ax
        push    ax
        mov     al, ah
        call    trh8
        pop     ax
%endif
        mov     [laststat], ah
        pop     ds
        stc
        retf    2
.ret:   pop     ds
        retf    2
.mtype: push    cs                      ; the disk base table of the medium
        pop     es
        mov     di, dtable
        xor     ah, ah
        jmp     .good
.dasd:  TRC     'd'
        cmp     dl, 4
        jae     .nodrv
        mov     ah, 1                   ; floppy, no change line
        jmp     .ok2
.nodrv: xor     ah, ah
.ok2:   pop     ds
        clc
        retf    2
.params:
        TRC     'p'
        cmp     dl, 4
        jae     .bad
        mov     cx, 5110h               ; max cylinder 81, 16 sectors per track: the most of the media (13, 15, 16);
                                        ; DISKCOPY refuses a medium with more sectors than the drive
        mov     bl, 4                   ; 1.44 MB type (FORMAT.EXE, SYS.EXE: 2HD)
%ifdef UNIFIED
        xor     dl, [uxor]
%endif
        cmp     dl, 2
        jb      .p2
        mov     cx, 2708h               ; the 2D drives: 40 cylinders, 8 sectors of 512 bytes
        mov     bl, 1
.p2:    mov     dx, 0104h               ; max head 1, 4 drives
        xor     ax, ax
        push    cs
        pop     es
        mov     di, dtable
        pop     ds
        clc
        retf    2
%ifdef UNIFIED
.bad:   jmp     hd_parm                 ; fmhdd.asm: the hard disk
%else
.bad:   mov     ah, 1
        jmp     .err
%endif

; read or write AL sectors: CH, CL, DH = cylinder, sector, head; DL = drive; ES:BX = buffer
rw:     mov     [u_ax], ax              ; the disk code has its own stack: the DOS init stack is small
        mov     [u_sp], sp
        mov     [u_ss], ss
        mov     ax, cs
        cli
        mov     ss, ax
        mov     sp, STKTOP
        sti
        mov     ax, [u_ax]
        TRC2    '.'
        push    bx
        push    cx
        push    dx
        push    si
        push    di
        mov     [v_op], ah
        mov     [v_es], es
        mov     [v_bx], bx
        mov     [v_cnt], al
        mov     [v_ok], al
        or      al, al
        jz      .done
        cmp     dl, 4
        jb      .drv
%ifdef UNIFIED
        jmp     hd_drv                  ; fmhdd.asm: the hard disk
%else
        mov     ah, 1
        jmp     .fail
%endif
.drv:
%ifdef UNIFIED
        jmp     med_drv                 ; fmmed.asm: the FDC of the unit and the kind of the medium (it comes back to .u0b)
%else
        mov     word [v_kind], 0D00h    ; drives 0, 1: the 2HD FDC (kind 0, 13 sectors); drives 2, 3: the 2D mini FDC (kind 1, 8 sectors)
        mov     word [v_fb], FCMD
        mov     byte [v_cyl], 81
        cmp     dl, 2
        jb      .u0
        sub     dl, 2
        mov     word [v_kind], 0801h
        mov     word [v_fb], 0FD18h
        mov     byte [v_cyl], 39
.u0:    mov     [v_drv], dl
%endif
.u0b:
        mov     al, cl
        and     al, 3Fh                 ; sector
        jz      .nsec
        cmp     al, [v_spt]
        ja      .nsec
        mov     [v_sec], al
        xor     ax, ax
        mov     al, ch
        mov     ah, cl
        mov     cl, 6
        shr     ah, cl                  ; cylinder bits 8-9
        xor     cx, cx
        mov     cl, [v_cyl]
        cmp     ax, cx
        ja      .nsec
        shl     ax, 1                   ; *2 + head
        add     al, dh
        adc     ah, 0
        xor     cx, cx
        mov     cl, [v_spt]
        mul     cx
        mov     cl, [v_sec]
        xor     ch, ch
        dec     cx
        add     ax, cx
        mov     [v_lsec], ax
        TRC     '2'
.loop:
%ifdef TRACE
        mov     al, [v_op]
        add     al, 'O'                 ; 'R' (2) or 'U' (3)
        call    con_out
        mov     ax, [v_lsec]
        call    trhex
%endif
%ifdef UNIFIED
        call    word [v_pfn]            ; phys, or gphys (fmmed.asm) for a 512 / 1024-byte sector medium
%else
        call    phys
%endif
        jc      .ioerr
        add     word [v_bx], 512
        inc     word [v_lsec]
        dec     byte [v_cnt]
        jnz     .loop
.done:  pop     di
        pop     si
        pop     dx
        pop     cx
        pop     bx
        call    usestack
        mov     al, [v_ok]
        xor     ah, ah
        jmp     int13.good
.nsec:  mov     ah, 4                   ; sector not found
        jmp     short .fail
.ioerr: mov     ah, [v_err]
.fail:  pop     di
        pop     si
        pop     dx
        pop     cx
        pop     bx
        call    usestack
        xor     al, al
        jmp     int13.err

; back to the stack of the caller (the return address of this call is on the private stack: it is popped first)
usestack:
        pop     word [u_ra]
        cli
        mov     ss, [u_ss]
        mov     sp, [u_sp]
        sti
        jmp     word [u_ra]

; transfer the logical sector v_lsec between the disk and the caller's buffer [v_es]:[v_bx]; CF set on an error (v_err)
; (the DMA goes to the caller's buffer itself, or through BOUNCE when the 512 bytes cross a 64KB DMA page: tgt, fin)
; Logical sector 0 is the boot sector: physical sectors 1-4 (128 bytes) of the boot track.  Logical sector k >= 1 is
; the 512-byte piece k-1 of the data tracks (the tracks after the boot track, 26 sectors of 256 bytes): 13 per
; track, 2 physical sectors each.  The rest of the boot track is not visible to the DOS.
; .lin: every track has 26 sectors of 256 bytes (kind 6): sector k = the piece k of the disk.
phys:   mov     ax, [v_lsec]
        cmp     byte [v_kind], 0
        je      .h
        mov     cx, 8                   ; 2D: no boot track, 8 pieces of 512 bytes per track side
        jmp     short .div
.h:     or      ax, ax
        jnz     .vol
        mov     byte [v_g], 0
        mov     byte [v_s2], 1
        mov     word [v_usize], 128
        jmp     short .go
.vol:   add     ax, 25                  ; the piece k - 1 from the physical track 2 on: the boot track is 0, track 1 is not used
.lin:   mov     cx, 13
.div:   xor     dx, dx
        div     cx                      ; ax = physical track, dx = 512-byte piece in it
        mov     [v_g], al
        shl     dx, 1
        inc     dx
        mov     [v_s2], dl
        mov     word [v_usize], 256
.go:    call    tgt
.u:     call    fdcunit
        jc      .e
        mov     ax, [v_usize]
        add     [v_boff], ax
        cmp     word [v_boff], 512
        jae     fin
        inc     byte [v_s2]
        cmp     byte [v_s2], 27
        jb      .u
        mov     byte [v_s2], 1
        inc     byte [v_g]
        jmp     .u
.e:     ret

fin:    cmp     byte [v_dir], 0
        jne     .r
        cmp     byte [v_op], 3
        je      .r
        push    es
        les     di, [v_bx]
        mov     si, BOUNCE
        mov     cx, 256
        cld
        rep     movsw
        pop     es
        clc
.r:     ret

uadr:   mov     ax, [v_es]
        mov     dx, ax
        mov     cl, 4
        shl     ax, cl
        mov     cl, 12
        shr     dx, cl
        add     ax, [v_bx]
        adc     dl, 0
        ret

tgt:    mov     word [v_boff], 0
        call    uadr
        mov     byte [v_dir], 1
        cmp     ax, 0FE00h
        jbe     b_set
        dec     byte [v_dir]
        cmp     byte [v_op], 3
        jne     b_on
        push    ds
        push    es
        push    cs
        pop     es
        mov     di, BOUNCE
        lds     si, [v_bx]
        mov     cx, 256
        cld
        rep     movsw
        pop     es
        pop     ds
b_on:
%ifdef UNIFIED
        mov     byte [c_drv], 0FFh
%endif
b_dma:  mov     ax, [b_dlo]
        mov     dl, [b_bank]
b_set:  mov     [v_dlo], ax
        mov     [v_bank], dl
        ret

; one sector of v_usize bytes: track v_g (cylinder v_g / 2, side v_g & 1), sector v_s2, to/from [v_bank]:[v_dlo] + v_boff
; As the boot ROM and the OS-9 disk driver do it: the drive register of the 2HD FDC gets the drive number only (bits 7
; and 6 clear), the one of the 2D FDC the number + 80h (motor on, then the spin-up time); it is written only when it
; does not hold that value already, and a newly selected drive is restored (the FDC has one track register).
; The end of a command is the IRQ bit of the FDC (base + 7, bit 6), with a time-out.
%ifdef UNIFIED
fdcprobe:
        mov     byte [v_try], 2         ; (two tries)
        jmp     short fdcunit.try
%endif
fdcunit:
        mov     byte [v_try], 4
.try:   mov     si, [v_fb]
        mov     bl, [v_kind]            ; BL = 0: the 2HD FDC (DMA channel 1), 1: the 2D FDC (channel 0)
        lea     dx, [si + 5]            ; FDRV
        in      al, dx
        and     al, 0C3h
        mov     ah, bl
        ror     ah, 1                   ; 2D: 80h
        or      ah, [v_drv]
        cmp     al, ah
        je      .sel
        mov     al, ah
        out     dx, al
        or      bl, bl
        jz      .d3
        mov     ah, 12                  ; 2D: the motor was off: about 1.7 s at 8 MHz
.d2:    call    dly
        dec     ah
        jnz     .d2
.d3:    mov     al, 0Ah                 ; restore
        call    fdccmd
.sel:   lea     dx, [si + 3]            ; FDAT: a data request left by the last command (a sector longer than the count) ends here
        in      al, dx
        ; DMA
        mov     dx, 1Ch
        out     dx, al
        mov     dl, 12h                 ; (DH is still 0 from mov dx, 1Ch)
        sub     dl, bl
        sub     dl, bl                  ; address port 12h / 10h
        mov     ax, [v_dlo]
        add     ax, [v_boff]
        out     dx, al
        mov     al, ah
        out     dx, al
        mov     ax, [v_usize]
        dec     ax
        inc     dx                      ; count port 13h / 11h
        out     dx, al
        mov     al, ah
        out     dx, al
        mov     dl, 21h
        sub     dl, bl                  ; bank port 21h / 20h
        mov     al, [v_bank]
        out     dx, al
        mov     al, 45h                 ; disk -> memory
        mov     bh, 80h                 ; BH = the FDC command
        cmp     byte [v_op], 3
        jne     .m
        mov     al, 49h                 ; memory -> disk
        mov     bh, 0A0h
.m:     mov     ah, 1
        sub     ah, bl                  ; channel number
        sub     al, bl                  ; 2D: the mode with channel 0 (the channel is bits 0-1)
        mov     dx, 1Bh
        out     dx, al
        mov     dx, 1Ah
        mov     al, ah
        out     dx, al
        ; FDC
        mov     al, [v_g]
        mov     ah, al
        and     al, 1
        shr     ah, 1                   ; AH = cylinder
        ; FSID bit 6 = density (1 = MFM, 0 = FM); the 2HD boot track (128-byte sectors) is FM, the rest is MFM
        ; (the OS-9 Boot module writes side + 40h to the side register of the 2D FDC too)
        cmp     byte [v_usize + 1], 0   ; 1 for 256-byte sectors
        je      .sid
        or      al, 40h
.sid:   lea     dx, [si + 4]            ; FSID
        out     dx, al
        dec     dx
        dec     dx                      ; FSEC
        mov     al, [v_s2]
        out     dx, al
        dec     dx                      ; FTRK
        in      al, dx
        cmp     al, ah
        je      .on
        inc     dx
        inc     dx                      ; FDAT: the target track
        mov     al, ah
        out     dx, al
        mov     al, 1Eh                 ; seek (with the head settling time and the verify)
        call    fdccmd
.on:    mov     al, bh
        call    fdccmd
        mov     bh, al
        and     al, 0DCh                ; not ready, write protect, record not found, CRC, lost data
        jz      .ok                     ; (carry clear)
        test    bh, 80h                 ; not ready (no drive, no disk, a time-out): no retries, the DOS asks
        jnz     .fail
        dec     byte [v_try]
        jz      .fail
        call    dly                     ; a drive that is not ready gets about 1 s
        mov     al, 0Ah                 ; restore: the next try seeks again
        call    fdccmd
        jmp     .try
.fail:  mov     si, errtab              ; the error code from the status
        cld
.s:     lodsw
        test    bh, al
        jz      .s
        mov     [v_err], ah
        stc
.ok:    ret
errtab: db      80h, 80h, 10h, 04h, 08h, 10h, 40h, 03h, 04h, 08h       ; status bit, code: not ready, sector not found, CRC, write protect, overrun

; about 0.14 s at 8 MHz
dly:    xor     cx, cx
.w:     loop    .w
        ret

; give the FDC (base SI) the command AL and wait for its end: AL = the status (80h after a time-out of some seconds)
fdccmd: mov     dx, si
        out     dx, al
        lea     dx, [si + 7]            ; bit 6 = the IRQ of the FDC
        mov     di, 8
        xor     cx, cx
.l:     in      al, dx
        test    al, 40h
        jnz     .d
        loop    .l
        dec     di
        jnz     .l
        mov     dx, si
        mov     al, 0D0h                ; force interrupt: the command ends
        out     dx, al
        mov     al, 80h
        ret
.d:     mov     dx, si
        in      al, dx
        ret

%ifdef UNIFIED
%include "src/fmhdd.asm"
%endif

%ifdef TRC2ON
trhex:  push    ax                      ; print AX as 4 hex digits and a blank
        mov     al, ah
        call    trh8
        pop     ax
        call    trh8
        mov     al, ' '
        jmp     con_out
trh8:   push    ax
        push    cx
        mov     cl, 4
        shr     al, cl
        pop     cx
        call    trh4
        pop     ax
        and     al, 0Fh
trh4:   add     al, '0'
        cmp     al, '9'
        jbe     .o
        add     al, 7
.o:     jmp     con_out
%endif

; ------------------------------------------------------------------ data
%ifdef STEPS
banner: db      0Dh, 0Ah, '*', 0Dh, 0Ah, 0
%else
banner: db      0Dh, 0Ah, 'PC/XT-style DOS for FM-11', 0Dh, 0Ah, 0
%endif
putcmd: db      03h, 1, 0               ; PUT, count 1, the character
inkcmd: db      29h, 0, 0               ; INKEY, no wait
cfgtab: dw      8                       ; length, model (FFh = PC), submodel, revision, feature bytes
        db      0FFh, 0, 0, 0, 0, 0, 0, 0
dtable: db      0DFh, 02h, 25h, 02h, 13, 2Ah, 0FFh, 50h, 0F6h, 0Fh, 08h

%ifdef UNIFIED
v_pfn:  dw      phys
m_med:  db      0FFh, 0FFh              ; per 2HD drive: 0FFh unknown
v_gen:  db      0
v_hoff: dw      0                       ; 0 or 512: the half of a 1024-byte sector
c_drv:  db      0FFh                    ; BOUNCE holds the 1024-byte sector of the drive c_drv (0FFh: none), track / sector c_gs
c_gs:   dw      0
%endif
v_op:   db      0
v_drv:  db      0
v_cnt:  db      0
v_sec:  db      0
v_ok:   db      0
v_err:  db      0
v_try:  db      0
v_g:    db      0
v_s2:   db      0
laststat: db    0
kbvalid: db     0
kbchar: db      0
kbscan: db      0
kbpend: db      0
kbpendv: db     0
v_sinit: db     0
kok:    db      0                       ; fmkey.asm is in place (s_boot)
subbusy: db     0                       ; non-zero while the shim talks to the sub CPU (the clock tick must not start a flush then)
memkb:  dw      0
%ifdef UNIFIED
%ifndef DEFCFG
%define DEFCFG 2
%endif
vinit:  db      0FFh                    ; the text mode to set at the start (REM FM11=XT AX), 0FFh = the default (XT: AX, DOSV: DOSV, WIDE: FM)
vbs:    db      0                       ; 10h: BS (REM FM11=XT AX BS): bit 4 of that mode
vser:   db      0                       ; -DSERCON: 1 = the RS-232C is the keyboard and the screen (REM FM11=XT AX SERIAL), INT 14h answers a time-out
vhi:    db      0                       ; 1: the high DOS (the XT configuration with 960KB or more RAM): IO.SYS places the DOS 80KB below the shim
vcfg:   db      DEFCFG                  ; the configuration: 0 the wide memory (PUT console), 1 wide + DOS/V text VRAM below the shim, 2 the XT style (B800h)
vdir:   db      0                       ; the FM mode is on: the console goes to the sub CPU routine (fmstr.s09), no text VRAM
x10:    dw      int10_c                 ; the first stop of the INT 10h of the text VRAM (s_boot: s_pre10)
%endif
v_dlo:  dw      0
v_bank: db      0
b_dlo:  dw      0
b_bank: db      0
v_dir:  db      0
v_kind: db      0
v_spt:  db      13
v_cyl:  db      81
v_fb:   dw      FCMD
v_bx:   dw      0
v_es:   dw      0
v_lsec: dw      0
v_boff: dw      0
v_usize: dw     0
ticklo: dw      0
midnite: db     0
u_ax:   dw      0
u_sp:   dw      0
u_ss:   dw      0
u_ra:   dw      0
tickhi: dw      0
%ifdef PADTEST
        times 6500 db 0A5h
%endif
%ifdef UNIFIED
; ---- the rest of the shim: 2560 bytes resident at TAIL (loaded by fmboot.asm), then at TAIL + 2560 the 6809 routine of the FM mode (sent to the
; sub CPU at the init, not resident)
TAIL    equ     2300h
        times   TAIL - ($ - $$) db 0    ; (negative: the part that fmboot.asm loads is larger than 8960 bytes)
%include "src/fmcon.asm"
%include "src/fmmed.asm"
        ; (negative: the resident rest is larger than 2560 bytes (CFGBUF, PREV), or cfgparse is shorter than KN, KO (320 bytes))
        times   TAIL + 2560 - ($ - $$) - ((cb_end - cfgparse) < 320) * 8000h db 0
%include "src/fmstreng.inc"
        times   1280 - str_englen db 0  ; (negative: fmstr.s09 does not fit before fmhdinit.asm)
section .hdi vstart=CFGBUF+1280 follows=.text align=1
%include "src/fmhdinit.asm"
        times   256 - ($ - $$) db 0
KEYM    equ     4400h
section .key vstart=KEYM follows=.hdi align=1
%include "src/fmkey.asm"
        times   1024 - ($ - $$) db 0
%endif
