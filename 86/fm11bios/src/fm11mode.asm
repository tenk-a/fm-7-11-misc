; FM11MODE.COM - text mode switch of the FM-11 MS-DOS (INT 10h AH=0F3h/F4h)
        bits 16
        cpu 8086
        org 100h
        xor bx, bx                      ; BL = the bits given, BH = which bits are given (the others stay)
        mov si, 81h
.sk:    lodsb
        cmp al, ' '
        je .sk
        cmp al, 9
        je .sk
        cmp al, 13
        je .show
        cmp al, '0'
        jb .words
        cmp al, '9'
        ja .words
        mov ah, [si]                    ; a number only when it is the whole word (437 is CP437, not mode 4)
        cmp ah, 13
        je .num
        cmp ah, ' '
        je .num
        cmp ah, 9
        jne .words
.num:   sub al, '0'
        mov bl, al
        mov bh, 0Fh
        jmp .w
.words: dec si
.w:     lodsb
        cmp al, 13
        je .chk
        cmp al, ' '                     ; (several words: SJIS FM BS)
        je .w
        cmp al, 9
        je .w
        or al, 20h                      ; lower case
        cmp al, 'r'
        je .raw
        cmp al, 'd'
        je .dv
        cmp al, 'a'
        je .ax
        cmp al, 's'
        je .sj
        cmp al, '4'
        je .cp
        cmp al, 'f'
        je .fm
        cmp al, 'e'
        je .ex
        cmp al, 'b'
        je .bs
        mov di, skip                    ; the other letters of the words
        mov cx, skipn
        repne scasb
        je .w
        jmp .usage
.raw:   inc si                          ; RAW: the 'a' and 'w' are not options
        inc si
        xor al, al
        jmp short .md
.dv:    mov al, 7                       ; DOSV = AX + the DOS/V text VRAM (INT 10h AH=0FEh gives its segment)
        jmp short .md
.ax:    mov ah, [si]
        or ah, 20h
        cmp ah, 'd'
        je .ad
        mov al, 3                       ; AX = CP437 + Shift-JIS (the AX has no FM font compatible half-width characters)
        jmp short .md
.sj:    mov al, 2
        jmp short .md
.cp:    mov al, 1
        jmp short .md
.fm:    mov al, 8                       ; FM = the FM mode: no text VRAM, the screen of the sub CPU with the FM control codes (INT 10h AH=0F6h)
.md:    or bl, al
        or bh, 0Fh
        jmp .w
.ad:    inc si                          ; AD = EX, AD2 = BS
        cmp byte [si], '2'
        jne .ex
        inc si
        jmp short .bs2
.bs:    inc si                          ; (the 's' of BS)
.bs2:   or bl, 10h                      ; BS: Shift-JIS by the sub ROM (FM-11BS / AD2 and later)
        or bh, 10h
        jmp .w
.ex:    and bl, 0EFh                    ; EX: Shift-JIS by the shim from the kanji ROM
        or bh, 10h
        jmp .w
.chk:   or bh, bh
        jz .usage
        mov ah, 0F4h
        int 10h
        not bh
        and al, bh
        or al, bl
        mov ah, 0F3h
        int 10h
.show:  mov ah, 0F4h
        int 10h
        mov bl, al
        call dbcs                       ; the DOS lead byte table follows the mode
        mov al, bl
        and al, 0Fh
        add al, '0'
        cmp al, '9'
        jbe .dg
        add al, 7                       ; (hex: 0Ah = FM + Shift-JIS)
.dg:    mov [num], al
        mov dx, m_mode
        mov ah, 9
        int 21h
        mov dx, num
        test bl, 10h
        jz .d1
        dec dx                          ; (13h: AX BS)
.d1:    mov ah, 9
        int 21h
        mov cl, bl
        mov al, bl
        and al, 7
        mov ah, 0
        mov bx, ax
        shl bx, 1
        mov dx, [names + bx]
        mov ah, 9
        int 21h
        mov bl, cl
        test bl, 8
        jz .nf
        mov dx, m_fm
        mov ah, 9
        int 21h
.nf:    mov dx, m_bs
        test bl, 10h
        jnz .pk
        mov dx, m_ex
        test bl, 2
        jz .nk
.pk:    mov ah, 9
        int 21h
.nk:    mov ah, 0F5h                    ; the configuration of the shim (CONFIG.SYS: REM FM11=WIDE | DOSV | XT)
        int 10h
        mov dx, c2
        cmp al, 2
        je .pc
        mov dx, c1
        cmp al, 1
        je .pc
        mov dx, c0
.pc:    mov ah, 9
        int 21h
        ret
.usage: mov dx, m_use
        mov ah, 9
        int 21h
        ret
;  the DBCS lead byte table of the DOS (INT 21h AH=63h) = 81h-9Fh, E0h-FCh when the mode has Shift-JIS (bit 1), else empty:
;  the commands (COMMAND.COM, CHKDSK, EDLIN ...) ask the DOS and so follow the mode
dbcs:   push bx
        push ds
        mov ax, 6300h
        int 21h                         ; DS:SI = the table (behind its length word)
        pop ax
        pop bx
        push ax
        mov ax, 6
        test bl, 2
        jnz .on
        xor ax, ax
.on:    mov [si - 2], ax
        mov word [si], 0
        mov word [si + 2], 0
        mov word [si + 4], 0
        test bl, 2
        jz .done
        mov word [si], 9F81h
        mov word [si + 2], 0FCE0h
.done:  pop ds
        ret
skip:   db '37ovxwjim'
skipn   equ $ - skip
names:  dw n0, n1, n2, n3, n4, n5, n6, n7
m_mode: db 'Text mode $'
        db '1'
num:    db '0: $'
n0:     db 'FM font codes (RAW)', 13, 10, '$'
n1:     db 'IBM CP437 converted to the FM font (437)', 13, 10, '$'
n2:     db 'FM font codes + Shift-JIS (SJIS)', 13, 10, '$'
n3:     db 'IBM CP437 converted + Shift-JIS (AX)', 13, 10, '$'
n4:     db 'FM font codes, DOS/V text VRAM (DOSV mode bit only)', 13, 10, '$'
n5:     db 'CP437, DOS/V text VRAM', 13, 10, '$'
n6:     db 'FM font codes + Shift-JIS, DOS/V text VRAM', 13, 10, '$'
n7:     db 'AX + the DOS/V text VRAM at BC00h (DOSV)', 13, 10, '$'
c0:     db 'Configuration 0: wide memory, no text VRAM (REM FM11=WIDE)', 13, 10, '$'
c1:     db 'Configuration 1: wide memory + DOS/V text VRAM below the shim (REM FM11=DOSV)', 13, 10, '$'
c2:     db 'Configuration 2: XT style, text VRAM at B800h (REM FM11=XT)', 13, 10, '$'
m_use:  db 'FM11MODE [RAW | 437 | AX | SJIS | DOSV] [FM] [EX | BS]   or 0..9', 13, 10
        db '  (bit 0 = CP437, bit 1 = Shift-JIS, bit 2 = DOS/V VRAM, bit 3 = FM;', 13, 10
        db '  AX = 3, DOSV = 7).  The parts not given stay as they are.', 13, 10
        db '  EX (or AD): Shift-JIS drawn by the shim from the kanji ROM (every FM-11)', 13, 10
        db '  BS (or AD2): Shift-JIS by the sub ROM itself (FM-11BS / AD2 and later)', 13, 10, '$'
m_fm:   db '  + FM: no text VRAM, the sub CPU screen, FM control codes (INT 10h AH=0F6h)', 13, 10, '$'
m_ex:   db '  + EX: Shift-JIS drawn by the shim from the kanji ROM', 13, 10, '$'
m_bs:   db '  + BS: Shift-JIS by the sub ROM (FM-11BS / AD2 and later)', 13, 10, '$'
