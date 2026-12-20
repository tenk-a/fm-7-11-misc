* name.asm: the name field of a directory entry (bit 7 ends the name)

                    ifndef    NAMELIB
NAMELIB             set       1

nmtrim              pshs      a,x
                    clrb
nmt1                lda       ,x
                    beq       nmt9
                    bmi       nmt2
                    leax      1,x
                    incb
                    cmpb      #DIR.FD-DIR.NM
                    blo       nmt1
                    bra       nmt9
nmt2                anda      #$7F
                    sta       ,x+
                    incb
nmt9                clr       ,x
                    puls      a,x,pc

nmmark              pshs      d,x
                    ldb       #DIR.FD-DIR.NM
nmm1                lda       ,x+
                    beq       nmm2
                    decb
                    bne       nmm1
                    leax      1,x
nmm2                leax      -2,x
                    lda       ,x
                    ora       #$80
                    sta       ,x
                    puls      d,x,pc

nmsame              pshs      d,x,y
                    ldb       #DIR.FD-DIR.NM
nms1                lda       ,x+
                    beq       nms2
                    bmi       nms3
                    eora      ,y+
                    anda      #$DF
                    bne       nms9
                    decb
                    bne       nms1
nms2                tst       ,y
                    bra       nms9
nms3                eora      ,y+
                    anda      #$5F
                    bne       nms9
                    tst       ,y
nms9                puls      d,x,y,pc

                    endc
