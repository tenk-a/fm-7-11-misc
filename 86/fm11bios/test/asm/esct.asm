; ESCT.COM - FMANSI.SYS: the PC-98 ESC sequences through DOS (handle 1); the answer of ESC[6n is read back and shown as rep=^[y;xR.
; Waits for a key at the end.
        bits 16
        cpu 8086
        org 100h
%define E 1Bh
        mov dx, p1
        mov cx, p1e - p1
        call wr
        mov di, rbuf
.r:     mov ah, 7
        int 21h
        cmp al, E
        jne .s
        mov al, '^'
.s:     stosb
        cmp al, 'R'
        je .d
        cmp di, rbufe
        jb .r
.d:     mov dx, rhead
        mov cx, di
        sub cx, dx
        call wr
        mov dx, p2
        mov cx, p2e - p2
        call wr
        mov ah, 8
        int 21h
        mov dx, p3
        mov cx, p3e - p3
        call wr
        ret
wr:     mov ah, 40h
        mov bx, 1
        int 21h
        ret
p1:     db E, '[2J', E, '[>5h', 'XXXXESC test', E, '[1;4H', E, '[1J'
        db E, '[3;10H', 'pos 3,10'
        db E, '[5;1H', 'ABCDEFGHIJ', E, '[5;4H', E, '[0K'
        db E, '[6;1H', 'ABCDEFGHIJ', E, '[6;4H', E, '[1K'
        db E, '[7;1H', '0123456789', E, '[2K', 'X'
        db E, '[9;1H', E, '[31mRED ', E, '[32mGRN ', E, '[33mYEL ', E, '[34mBLU ', E, '[35mMAG ', E, '[36mCYN ', E, '[37mWHT ', E, '[30mBLK', E, '[m'
        db E, '[10;1H', E, '[17mRED ', E, '[20mGRN ', E, '[21mYEL ', E, '[18mBLU ', E, '[19mMAG ', E, '[22mCYN ', E, '[23mWHT', E, '[0m'
        db E, '[11;1H', E, '[41mRED ', E, '[42mGRN ', E, '[43mYEL ', E, '[44mBLU ', E, '[45mMAG ', E, '[46mCYN ', E, '[47mWHT', E, '[0m'
        db ' ', E, '[7mREV', E, '[0;5m BLINK', E, '[0;1m BOLD', E, '[0;4;33m UL', E, '[0;8m HIDDEN', E, '[16m SECRET', E, '[m <'
        db E, '[13;20H', 'a', E, '[2B', 'b', E, '[3C', 'c', E, '[A', 'd', E, '[5D', 'e'
        db E, '[17;1H', 'save', E, '[36m', E, '[s', E, '[m', E, '[18;30H', 'far', E, '[u', '+restored', E, '[m'
        db E, '[19;1H', 'L1', E, '[20;1H', 'L2', E, '[21;1H', 'L3', E, '[22;1H', 'L4'
        db E, '[20;5H', E, '[M', E, '[20;5H', E, '[1L', 'INS'
        db E, '[25;1H', 'junk', E, '[24;1H', 'keep|gone', E, '[24;6H', E, '[J'
        db E, '=', 20h + 24, 20h + 0, 'eq'
        db E, '[23;40H', 'x', E, 'D', 'y', E, 'M', 'z', E, 'E', 'w'
        db E, '[22;5H', E, '[6n'
p1e:
rhead:  db E, '[15;40H', 'rep='
rbuf:   times 16 db 0
rbufe:
p2:     db E, '[14;40H', 'G', E, '[50G', 'g', E, '[16d', 'd'
        db E, '[1;40H', E, '[>1h', E, '[>1l', E, '[>3l', E, ')0', E, '[=7h', E, '[99zend', E, '[>5l'
p2e:
p3:     db E, '*'
p3e:
