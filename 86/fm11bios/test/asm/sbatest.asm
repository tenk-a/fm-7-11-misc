; SBATEST.COM - SBA row sweep without attributes (an example: copy others from git history)
        bits 16
        cpu 8086
        org 100h
        mov ah, 0F0h
        mov bx, msg
        mov cx, len
        int 10h
        ret
%macro LINE 3                           ; row, label text, attribute
        db 12h, 0, %1
        db 11h, 7, %2
        db 12h, 40, %1
        db 11h, %3, 'SAMPLE text 123', 11h, 7
%endmacro
msg:    db 0Ch
        db 'raw write: SF attribute bits, rows 2-11; SBA row sweep 7/9 at right', 0Dh, 0Ah
        LINE 2, 'attr 17h', 17h
        LINE 3, 'attr 27h', 27h
        LINE 4, 'attr 47h', 47h
        LINE 5, 'attr 87h', 87h
        LINE 6, 'attr 0Fh', 0Fh
        LINE 7, 'attr 1Fh', 1Fh
        LINE 8, 'attr 2Fh', 2Fh
        LINE 9, 'attr 4Fh', 4Fh
        LINE 10, 'attr 8Fh', 8Fh
        LINE 11, 'attr 07h', 07h
        db 12h, 70, 7, 'r7'
        db 12h, 70, 9, 'r9'
        db 12h, 70, 12, 'r12'
        db 12h, 70, 13, 'r13'
        db 12h, 70, 5, 'r5 abcdef', 12h, 74, 5, 05h
len     equ $ - msg
