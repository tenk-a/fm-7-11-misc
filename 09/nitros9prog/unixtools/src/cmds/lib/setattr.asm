* setattr.asm: set the attributes of the open path A to B
* by SS.FD, or by SS.Attr where SS.FD leaves the attributes alone

setattr             pshs      d,x,y
                    leas      -1,s
                    bsr       sa.get
                    bcs       sa.err
                    beq       sa.ok
                    lda       2,s
                    sta       ,s
                    leax      ,s
                    ldy       #1
                    lda       1,s
                    ldb       #SS.FD
                    os9       I$SetStt
                    bcs       sa1
                    bsr       sa.get
                    bcs       sa.err
                    beq       sa.ok
sa1                 ldb       2,s
                    clra
                    tfr       d,x
                    lda       1,s
                    ldb       #SS.Attr
                    os9       I$SetStt
                    bcs       sa.err
                    bsr       sa.get
                    bcs       sa.err
                    beq       sa.ok
                    ldb       #E$UnkSvc
                    bra       sa.err
sa.ok               leas      1,s
                    andcc     #^Carry
                    puls      d,x,y,pc
sa.err              leas      1,s
                    stb       1,s
                    orcc      #Carry
                    puls      d,x,y,pc

sa.get              leax      2,s
                    lda       3,s
                    ldy       #1
                    ldb       #SS.FD
                    os9       I$GetStt
                    bcs       sag9
                    lda       2,s
                    eora      4,s
sag9                rts
