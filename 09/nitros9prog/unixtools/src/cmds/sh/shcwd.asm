* shcwd.asm: the working directory as $PWD

pwdnm               fcc       "PWD"
pwdeq               fcn       "PWD="

cwdinit             leax      pwdnm,pcr
                    ldb       #3
                    lbsr      varfind
                    bcc       cwi9
                    leax      cwdbuf+PATHMAX-1,u
                    clr       ,x
                    stx       <cwp
                    leax      rel,u
                    ldd       #$2E00
                    std       ,x
                    lda       #$FF
                    sta       <cwwant
                    lbsr      cwscan
                    bcs       cwi.root
                    leax      devnm,u
                    ldb       #SS.DevNm
                    os9       I$GetStt
                    pshs      cc
                    os9       I$Close
                    puls      cc
                    bcs       cwi.root
cwi1                ldd       <cwcur
                    cmpd      <cwpar
                    bne       cwi2
                    lda       <cwcur+2
                    cmpa      <cwpar+2
                    beq       cwi5
cwi2                ldd       <cwcur
                    std       <cwwant
                    lda       <cwcur+2
                    sta       <cwwant+2
                    leax      rel,u
                    lbsr      strlen
                    leax      d,x
                    cmpd      #PATHMAX-4
                    bhs       cwi.root
                    cmpd      #1
                    bne       cwi3
                    leax      -1,x
                    bra       cwi4
cwi3                lda       #'/
                    sta       ,x+
cwi4                ldd       #"..
                    std       ,x++
                    clr       ,x
                    bsr       cwscan
                    bcs       cwi.root
                    os9       I$Close
                    tst       <cwfound
                    bne       cwi1
cwi.root            leax      cwdbuf+PATHMAX-1,u
                    clr       ,x
                    stx       <cwp
                    leax      devnm,u
                    ldd       #'D*256+'D+$80
                    std       ,x
cwi5                leay      cwdbuf,u
                    leax      pwdeq,pcr
                    lbsr      strcpy
                    leay      4,y
                    leax      devnm,u
                    lda       ,x
                    anda      #$DF
                    cmpa      #'D
                    bne       cwi6
                    lda       1,x
                    anda      #$DF
                    cmpa      #'D+$80
                    beq       cwi7
cwi6                lda       #'/
                    sta       ,y+
cwi6a               lda       ,x+
                    bmi       cwi6b
                    sta       ,y+
                    bra       cwi6a
cwi6b               anda      #$7F
                    sta       ,y+
cwi7                ldx       <cwp
                    tst       ,x
                    bne       cwi8
                    leax      rootnm,pcr
                    pshs      y
                    leay      cwdbuf+4,u
                    cmpy      ,s
                    puls      y
                    bne       cwi9a
cwi8                lbsr      strcpy
                    bra       cwi9b
cwi9a               clr       ,y
cwi9b               leax      cwdbuf,u
                    lda       #V.EXP
                    lbsr      varset
cwi9                rts

cwscan              clr       <cwfound
                    leax      rel,u
                    lda       #DIR.+READ.
                    os9       I$Open
                    bcs       cws9
                    pshs      a
cws1                lda       ,s
                    leax      dent,u
                    lbsr      readdir
                    bcs       cws8
                    ldd       ,x
                    cmpd      #$2E00
                    bne       cws2
                    ldd       DE.LSN,x
                    std       <cwcur
                    lda       DE.LSN+2,x
                    sta       <cwcur+2
                    bra       cws1
cws2                cmpd      #"..
                    bne       cws3
                    tst       2,x
                    bne       cws3
                    ldd       DE.LSN,x
                    std       <cwpar
                    lda       DE.LSN+2,x
                    sta       <cwpar+2
                    bra       cws1
cws3                ldd       DE.LSN,x
                    cmpd      <cwwant
                    bne       cws1
                    lda       DE.LSN+2,x
                    cmpa      <cwwant+2
                    bne       cws1
                    inc       <cwfound
                    lbsr      strlen
                    addd      #1
                    pshs      d
                    ldd       <cwp
                    subd      ,s++
                    tfr       d,y
                    pshs      y
                    leay      cwdbuf+16,u
                    cmpy      ,s
                    puls      y
                    bhi       cws1
                    sty       <cwp
                    lda       #'/
                    sta       ,y+
cws4                lda       ,x+
                    beq       cws1
                    sta       ,y+
                    bra       cws4
cws8                cmpb      #E$EOF
                    bne       cws.e
                    puls      a
                    andcc     #^Carry
                    rts
cws.e               puls      a
                    pshs      b
                    os9       I$Close
                    puls      b
                    orcc      #Carry
cws9                rts

newpwd              pshs      x
                    leay      cwdbuf,u
                    leax      pwdeq,pcr
                    lbsr      strcpy
                    leay      4,y
                    ldx       ,s
                    lda       ,x
                    cmpa      #'/
                    beq       np2
                    leax      pwdnm,pcr
                    ldb       #3
                    lbsr      varget
                    bcs       np2
np1                 lda       ,x+
                    beq       np1a
                    sta       ,y+
                    bra       np1
np1a                lda       -1,y
                    cmpa      #'/
                    bne       np2
                    leay      -1,y
np2                 clr       ,y
                    puls      x
np3                 lda       ,x
                    beq       np9
                    cmpa      #'/
                    bne       np4
                    leax      1,x
                    bra       np3
np4                 ldd       ,x
                    cmpd      #$2E00
                    beq       np.dot
                    cmpd      #"./
                    beq       np.dot
                    cmpd      #"..
                    bne       np5
                    lda       2,x
                    beq       np.up
                    cmpa      #'/
                    beq       np.up
np5                 pshs      y
                    leay      cwdbuf+4,u
                    cmpy      ,s
                    puls      y
                    bne       np6
                    ldd       ,x
                    cmpd      #"dd
                    bne       np6
                    lda       2,x
                    beq       np.dd
                    cmpa      #'/
                    bne       np6
np.dd               leax      2,x
                    bra       np3
np6                 lda       #'/
                    sta       ,y+
np7                 lda       ,x
                    beq       np8
                    cmpa      #'/
                    beq       np8
                    sta       ,y+
                    leax      1,x
                    pshs      y
                    leay      cwdbuf+PATHMAX-2,u
                    cmpy      ,s
                    puls      y
                    bhi       np7
np8                 clr       ,y
                    bra       np3
np.dot              leax      1,x
                    bra       np3
np.up               leax      2,x
                    pshs      x
np.u1               pshs      y
                    leay      cwdbuf+4,u
                    cmpy      ,s
                    puls      y
                    beq       np.u3
                    lda       ,-y
                    cmpa      #'/
                    bne       np.u1
                    pshs      y
                    leay      cwdbuf+4,u
                    cmpy      ,s
                    puls      y
                    bne       np.u2
                    lda       1,y
                    cmpa      #'A
                    blo       np.u2
                    cmpa      #'Z
                    bhi       np.u2
np.u1b              lda       ,y+
                    bne       np.u1b
                    leay      -1,y
                    bra       np.u3
np.u2               clr       ,y
np.u3               puls      x
                    bra       np3
np9                 pshs      y
                    leay      cwdbuf+4,u
                    cmpy      ,s
                    puls      y
                    bne       np9a
                    ldd       #'/*256
                    std       ,y
np9a                leax      cwdbuf,u
                    lda       #V.EXP
                    lbra      varset
