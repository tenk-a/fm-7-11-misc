; FMC.COM - the FM mode (INT 10h AH=0F6h: FM control codes + Shift-JIS, src/fmcon.asm, fmstr.s09).  UTF-8 source: nasm gets its CP932 copy (iconv).
; Page 1: colours, reverse, bright, locate, kanji, the wrap of a kanji at the end of a line, erase to the end of the line, a character over a half of a
; kanji, literal FM font codes (10h c).  (a key)  Page 2: 30 lines with kanji (scrolling).  (a key)  Page 3: the DOS console with Shift-JIS.
        bits 16
        cpu 8086
        org 100h
        mov bx, p1
        mov cx, p1len
        call fm
        call key
        mov bx, p2
        mov cx, p2len
        call fm
        call key
        mov dx, p3
        mov ah, 9
        int 21h
        ret
fm:     push cs
        pop es
        mov ah, 0F6h
        int 10h
        ret
key:    xor ah, ah
        int 16h
        ret

%define CRLF 13, 10
%macro  ATT 1
        db 11h, %1
%endmacro
%macro  LOC 2
        db 12h, %1, %2
%endmacro

p1:     db 0Ch
        ATT 7
        db 'FM mode test: INT 10h AH=0F6h, FM control codes + Shift-JIS', CRLF, CRLF
%assign c 1
%rep 7
        ATT c
        db '色', '0' + c, ' '
%assign c c + 1
%endrep
        ATT 7
        db CRLF
        ATT 0Ch
        db ' 反転 Reverse '
        ATT 0Ah
        db ' 赤の反転 '
        ATT 27h
        db ' 明るい白 Bright '
        ATT 7
        db CRLF
        LOC 40, 16
        db '(40,16) 位置指定 locate'
        LOC 0, 6
        db '日本語の表示テスト　漢字とかなとカナ　ＡＢＣ　ｱｲｳ(半角カナ)'
        LOC 77, 8
        db 'X漢字'
        LOC 0, 10
        db 'ERASE-THIS-LINE-FROM-COLUMN-5'
        LOC 5, 10
        db 5
        LOC 0, 12
        db '漢字漢字'
        LOC 1, 12
        db 'A'
        LOC 0, 14
        db 'literal 10h:', 10h, 95h, 10h, 96h, 10h, 98h, 10h, 99h, 10h, 9Bh, 10h, 9Ah
        LOC 0, 20
        db 'page 1: a key'
p1len   equ $ - p1

p2:     db 0Ch
%assign i 1
%rep 30
        ATT 1 + i % 7
        db 'Line ', '0' + i / 10, '0' + i % 10, ' 行', '0' + i / 10, '0' + i % 10, ' の漢字 kanji scroll test', CRLF
%assign i i + 1
%endrep
        ATT 7
        db 'page 2: 30 lines scrolled, a key'
p2len   equ $ - p2

p3:     db 13, 10, 'DOS console: 日本語の出力 (INT 21h AH=09h)', 13, 10, '$'
