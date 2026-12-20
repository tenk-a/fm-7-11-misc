* link.asm: directory entries written directly (ln, mv)

dscan               pshs      d,x,y,u
                    ldd       #$FFFF
                    std       <dfree
                    std       <dpos
                    ldy       #0
ds1                 lda       ,s
                    leax      lkent,u
                    pshs      y
                    ldy       #DIR.SZ
                    os9       I$Read
                    puls      y
                    bcs       ds.end
                    lda       ,x
                    bne       ds2
                    ldd       <dfree
                    cmpd      #$FFFF
                    bne       ds8
                    sty       <dfree
                    bra       ds8
ds2                 cmpa      #$AE
                    bne       ds3
                    ldd       DIR.FD,x
                    std       <ddot
                    lda       DIR.FD+2,x
                    sta       <ddot+2
                    bra       ds8
ds3                 ldd       ,x
                    cmpd      #$2EAE
                    bne       ds4
                    ldd       DIR.FD,x
                    std       <ddotdot
                    lda       DIR.FD+2,x
                    sta       <ddotdot+2
                    bra       ds8
ds4                 ldd       <dpos
                    cmpd      #$FFFF
                    bne       ds8
                    pshs      y
                    ldy       2+2,s
                    bsr       dsame
                    puls      y
                    bne       ds8
                    sty       <dpos
                    ldd       DIR.FD,x
                    std       <dlsn
                    lda       DIR.FD+2,x
                    sta       <dlsn+2
ds8                 leay      DIR.SZ,y
                    bra       ds1
ds.end              cmpb      #E$EOF
                    bne       ds.err
                    ldd       <dfree
                    cmpd      #$FFFF
                    bne       ds9
                    sty       <dfree
ds9                 ldd       <dpos
                    cmpd      #$FFFF
                    bne       ds.ok
                    ldb       #E$PNNF
ds.err              stb       1,s
                    orcc      #Carry
                    puls      d,x,y,u,pc
ds.ok               andcc     #^Carry
                    puls      d,x,y,u,pc

dsame               bra       nmsame

dput                pshs      d,x,y,u
                    leay      lkent,u
                    ldb       #DIR.SZ
dp1                 clr       ,y+
                    decb
                    bne       dp1
                    leay      lkent,u
dp2                 lda       ,x+
                    sta       ,y+
                    tst       ,x
                    bne       dp2
                    leax      lkent,u
                    lbsr      nmmark
                    leay      lkent,u
                    ldd       <dlsn
                    std       DIR.FD,y
                    lda       <dlsn+2
                    sta       DIR.FD+2,y
                    ldd       <dfree
                    bsr       dseek
                    bcs       dp.err
dp.wr               lda       ,s
                    leax      lkent,u
                    ldy       #DIR.SZ
                    os9       I$Write
                    bcc       dp9
dp.err              stb       1,s
dp9                 puls      d,x,y,u,pc

dclr                pshs      d,x,y,u
                    ldd       <dpos
                    bsr       dseek
                    bcs       dp.err
                    clr       lkent,u
                    lda       ,s
                    leax      lkent,u
                    ldy       #1
                    os9       I$Write
                    bcc       dp9
                    bra       dp.err

dseek               pshs      u
                    tfr       d,u
                    lda       2+2,s
                    ldx       #0
                    os9       I$Seek
                    puls      u,pc

dsetdd              pshs      d,x,y,u
                    ldd       #0
                    bsr       dseek
                    bcs       dp.err
                    lda       ,s
                    leax      lkent,u
                    ldy       #DIR.SZ
                    os9       I$Read
                    bcs       dp.err
                    ldd       ,x
                    cmpd      #$2EAE
                    beq       dsd1
                    ldb       #E$BPNam
                    orcc      #Carry
                    bra       dp.err
dsd1                ldy       4,s
                    ldd       ,y
                    std       DIR.FD,x
                    lda       2,y
                    sta       DIR.FD+2,x
                    ldd       #0
                    bsr       dseek
                    bcs       dp.err
                    bra       dp.wr

devname             pshs      d
                    ldb       #SS.DevNm
                    os9       I$GetStt
                    bcc       dvn9
                    stb       1,s
dvn9                puls      d,pc

lnkinc              pshs      d,x,y,u
                    leax      lkdev+1,u
                    bsr       devname
                    bcs       dp.err
                    lda       #'/
                    sta       lkdev,u
li1                 lda       ,x+
                    bpl       li1
                    anda      #$7F
                    sta       -1,x
                    ldd       #'@*256
                    std       ,x
                    leax      lkdev,u
                    lda       #UPDAT.
                    os9       I$Open
                    bcs       dp.err
                    sta       <lkpath
                    bsr       liseek
                    bcs       li.err
                    leax      lkent,u
                    ldy       #1
                    lda       <lkpath
                    os9       I$Read
                    bcs       li.err
                    inc       ,x
                    bne       li2
                    ldb       #E$Full
                    bra       li.err
li2                 bsr       liseek
                    bcs       li.err
                    leax      lkent,u
                    ldy       #1
                    lda       <lkpath
                    os9       I$Write
                    bcs       li.err
                    lda       <lkpath
                    os9       I$Close
                    puls      d,x,y,u,pc
li.err              pshs      b
                    lda       <lkpath
                    os9       I$Close
                    puls      b
                    orcc      #Carry
                    bra       dp.err
liseek              pshs      u
                    ldx       <dlsn
                    ldb       <dlsn+2
                    lda       #FD.LNK
                    exg       a,b
                    tfr       d,u
                    lda       <lkpath
                    os9       I$Seek
                    puls      u,pc

splitp              pshs      d
                    ldy       #0
                    pshs      x
sp1                 lda       ,x+
                    beq       sp2
                    cmpa      #'/
                    bne       sp1
                    leay      -1,x
                    bra       sp1
sp2                 puls      x
                    cmpy      #0
                    beq       sp.dot
                    pshs      x
                    cmpy      ,s++
                    beq       sp.err
                    clr       ,y+
                    tst       ,y
                    beq       sp.err
                    andcc     #^Carry
                    puls      d,pc
sp.dot              leay      ,x
                    leax      sp.dotn,pcr
                    andcc     #^Carry
                    puls      d,pc
sp.err              ldb       #E$BPNam
                    stb       1,s
                    orcc      #Carry
                    puls      d,pc
sp.dotn             fcn       "."

okname              pshs      d,x,y
                    os9       F$PrsNam
                    bcs       okn.err
                    tst       ,y
                    bne       okn.bad
                    cmpb      #29
                    bhi       okn.bad
                    andcc     #^Carry
                    puls      d,x,y,pc
okn.bad             ldb       #E$BPNam
okn.err             stb       1,s
                    orcc      #Carry
                    puls      d,x,y,pc

                    use       lib/name.asm
