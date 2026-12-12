; FFT.COM - FMANSI.SYS: the $FF commands of 9dOS (FF number arguments; u8 = value + 32, s8 = value + 128) through DOS (handle 1),
; the control code mode 0 (row 18) and the last line in the raw mode of the device.  Waits for a key at the end.
        bits 16
        cpu 8086
        org 100h
%define F 0FFh
%define U(n) (n + 32)
%define S(n) (n + 128)
        mov dx, p1
        mov cx, p1e - p1
        call wr
        mov ax, 4400h
        mov bx, 1
        int 21h
        push dx
        xor dh, dh
        or dl, 20h
        mov ax, 4401h
        int 21h
        mov dx, p2
        mov cx, p2e - p2
        call wr
        pop dx
        xor dh, dh
        mov ax, 4401h
        mov bx, 1
        int 21h
        mov ah, 8
        int 21h
        mov dx, p3
        mov cx, p3e - p3
wr:     mov ah, 40h
        mov bx, 1
        int 21h
        ret
p1:     db F, 2Ch, F, 20h, S(0), 'FF test ', F, F, '<'
        db F, 27h, U(10), U(2), 'go(10,2)', F, 28h, S(5), S(1), 'mv', F, 29h, S(-3), 'x', F, 2Ah, S(1), 'y'
        db F, 27h, U(0), U(5), F, 25h, S(2), 'RED ', F, 25h, S(4), 'GRN ', F, 25h, S(6), 'YEL ', F, 25h, S(1), 'BLU '
        db F, 25h, S(3), 'MAG ', F, 25h, S(5), 'CYN ', F, 25h, S(7), 'WHT ', F, 25h, S(10), 'BRIGHT ', F, 2Dh
        db F, 26h, S(1), 'BG', F, 2Dh, ' ', F, 24h, S(1), 'REV', F, 2Dh, ' ', F, 23h, S(12h), 'ATCOL', F, 2Dh, ' <'
        db F, 27h, U(20), U(7), F, 2Bh, U(6), U(3), 'abcdefghijklmnopqrstuvwxyz', F, 2Bh, U(0), U(0)
        db F, 27h, U(30), U(7), F, 2Bh, U(6), U(3), F, 2Eh, S(0), 'abcdefghij', 13, 10, 'XY', F, 27h, U(1), U(2), 'Z'
        db F, 2Eh, S(1), F, 2Bh, U(0), U(0)
        db F, 27h, U(0), U(11), '0123456789', F, 31h, U(5), '*', F, 32h, U(12), '#'
        db F, 27h, U(0), U(14), 'ABCDEFGHIJ', F, 31h, U(3), F, 60h, S(0)
        db F, 27h, U(0), U(15), 'ABCDEFGHIJ', F, 31h, U(2), F, 67h, U(3)
        db F, 27h, U(0), U(16), 'ABCDEFGHIJ', F, 31h, U(2), F, 66h, U(2)
        db F, 27h, U(0), U(17), 'sv', F, 62h, F, 27h, U(40), U(17), 'far', F, 63h, '+rs'
        db F, 27h, U(0), U(19), 'r19', 13, 10, 'r20', 13, 10, 'r21', 13, 10, 'r22', 13, 10, 'r23'
        db F, 6Ah, U(20), U(22), F, 27h, U(0), U(22), 10, 'new', F, 68h, U(1), F, 69h, U(1), F, 6Bh
        db F, 21h, S(1), F, 22h, S(1), F, 2Fh, U(25), F, 30h, U(0), F, 7Fh, F, 27h, U(0), U(24)
p1e:
p2:     db F, 27h, U(0), U(18), F, 33h, U(0)
%assign c 0
%rep 32
        db c
%assign c c + 1
%endrep
        db 7Fh, 1Bh, '[m', F, 25h, S(2), 'R', F, 33h, U(1), F, 2Dh
        db ' ', F, 34h, U(0Dh), F, 34h, U(0Ah), F, 34h, U(1Bh), F, 34h, U('A'), F, 34h, U(7Fh), F, 27h, U(0), U(24)
        db F, 25h, S(2), 'RAW', F, 2Dh, ' ok', F, 20h, S(1)
p2e:
p3:     db F, 2Ch
p3e:
