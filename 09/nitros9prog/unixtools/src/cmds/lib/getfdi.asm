* getfdi.asm: read a file descriptor by its sector number
* A = a path on the device, X = buffer, Y = the LSN (3 bytes), B = count
* (by SS.FDInf, else from the raw device; a driver may take an unknown call
* without an error, so the buffer is marked first)

getfdi              pshs      d,x,y,u
                    pshs      b
                    lda       ,y
                    ldb       ,s+
                    ldu       1,y
                    tfr       d,y
                    lda       #SHARE.
                    sta       ,x
                    lda       ,s
                    ldb       #SS.FDInf
                    os9       I$GetStt
                    bcs       gfd1
                    lda       ,x
                    cmpa      #SHARE.
                    bne       gfd8
                    bra       gfd2
gfd1                cmpb      #E$UnkSvc
                    bne       gfd.err
gfd2                leas      -36,s
                    leax      1,s
                    lda       36,s
                    ldb       #SS.DevNm
                    os9       I$GetStt
                    bcs       gfr9
                    lda       #'/
                    sta       ,s
gfr1                lda       ,x+
                    bpl       gfr1
                    anda      #$7F
                    sta       -1,x
                    ldd       #'@*256
                    std       ,x
                    leax      ,s
                    lda       #READ.
                    os9       I$Open
                    bcs       gfr9
                    sta       ,s
                    ldy       40,s
                    ldx       ,y
                    lda       2,y
                    clrb
                    tfr       d,u
                    lda       ,s
                    os9       I$Seek
                    bcs       gfr2
                    ldx       38,s
                    ldb       37,s
                    clra
                    tfr       d,y
                    lda       ,s
                    os9       I$Read
gfr2                pshs      cc,b
                    lda       2,s
                    os9       I$Close
                    puls      cc,b
gfr9                leas      36,s
                    bcs       gfd.err
gfd8                andcc     #^Carry
                    puls      d,x,y,u,pc
gfd.err             stb       1,s
                    orcc      #Carry
                    puls      d,x,y,u,pc
