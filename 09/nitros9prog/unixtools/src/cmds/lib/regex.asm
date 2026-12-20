* regex.asm: regular expressions (grep, sed)

search              lda       ,y
                    cmpa      #'^
                    bne       sr1
                    leay      1,y
                    stx       <rxbeg
                    lbra      here
sr1                 pshs      x
sr2                 stx       <rxbeg
                    lbsr      here
                    beq       sr8
                    tst       ,x+
                    bne       sr2
                    lda       #1
sr8                 puls      x,pc

here                pshs      x,y
hr1                 lda       ,y
                    beq       hr.yes
                    cmpa      #'$
                    bne       hr2
                    tst       1,y
                    bne       hr2
                    tst       ,x
                    bne       hr.no
                    bra       hr.yes
hr2                 lbsr      atomlen
                    lda       b,y
                    cmpa      #'*
                    beq       hr.star
                    tst       <rx.e
                    beq       hr3
                    cmpa      #'+
                    beq       hr.plus
                    cmpa      #'?
                    beq       hr.opt
hr3                 tst       ,x
                    beq       hr.no
                    lda       ,x
                    lbsr      atomis
                    bne       hr.no
                    leax      1,x
                    leay      b,y
                    bra       hr1
hr.yes              stx       <rxend
hr.ok               clra
                    puls      x,y,pc
hr.no               lda       #1
                    puls      x,y,pc
hr.star             pshs      x,y
                    leay      b,y
                    leay      1,y
hs1                 lda       ,x
                    beq       hs2
                    pshs      y
                    ldy       4,s
                    lbsr      atomis
                    puls      y
                    bne       hs2
                    leax      1,x
                    bra       hs1
hs2                 bsr       here
                    beq       hs.yes
                    cmpx      ,s
                    beq       hs.no
                    leax      -1,x
                    bra       hs2
hs.yes              leas      4,s
                    bra       hr.ok
hs.no               leas      4,s
                    bra       hr.no
hr.plus             tst       ,x
                    beq       hr.no
                    lda       ,x
                    lbsr      atomis
                    bne       hr.no
                    leax      1,x
                    bra       hr.star
hr.opt              pshs      x,y
                    leay      b,y
                    leay      1,y
                    lda       ,x
                    beq       ho1
                    pshs      y
                    ldy       4,s
                    lbsr      atomis
                    puls      y
                    bne       ho1
                    leax      1,x
                    bsr       here
                    beq       hs.yes
                    leax      -1,x
ho1                 bsr       here
                    beq       hs.yes
                    bra       hs.no

atomlen             lda       ,y
                    ldb       #2
                    cmpa      #'\
                    beq       al9
                    decb
                    cmpa      #'[
                    bne       al9
                    pshs      y
                    leay      1,y
                    lda       ,y
                    cmpa      #'^
                    bne       al1
                    leay      1,y
al1                 lda       ,y+
                    beq       al3
al2                 lda       ,y+
                    beq       al3
                    cmpa      #']
                    bne       al2
                    bra       al4
al3                 leay      -1,y
al4                 tfr       y,d
                    subd      ,s
                    puls      y
al9                 rts

atomis              pshs      b,y
                    tst       <rx.i
                    beq       ai1
                    lbsr      upper
ai1                 ldb       ,y
                    cmpb      #'.
                    beq       ai.yes
                    cmpb      #'\
                    bne       ai2
                    ldb       1,y
                    bra       ai3
ai2                 cmpb      #'[
                    beq       ai.set
ai3                 pshs      a
                    tfr       b,a
                    tst       <rx.i
                    beq       ai4
                    lbsr      upper
ai4                 cmpa      ,s+
                    puls      b,y,pc
ai.yes              clra
                    puls      b,y,pc
ai.set              leay      1,y
                    pshs      a
                    clrb
                    lda       ,y
                    cmpa      #'^
                    bne       as1
                    leay      1,y
                    incb
as1                 pshs      b
                    clr       ,-s
                    ldb       ,y+
                    bra       as3
as2                 ldb       ,y+
                    beq       as8
                    cmpb      #']
                    beq       as8
as3                 bsr       foldb
                    lda       ,y
                    cmpa      #'-
                    bne       as5
                    lda       1,y
                    beq       as5
                    cmpa      #']
                    beq       as5
                    leay      2,y
                    pshs      b
                    tfr       a,b
                    bsr       foldb
                    lda       3,s
                    cmpa      ,s
                    blo       as4
                    pshs      b
                    cmpa      ,s+
                    bhi       as4
                    inc       1,s
as4                 leas      1,s
                    bra       as2
as5                 lda       2,s
                    pshs      b
                    cmpa      ,s+
                    bne       as2
                    inc       ,s
                    bra       as2
as8                 lda       ,s+
                    beq       as9
                    lda       #1
as9                 eora      ,s+
                    leas      1,s
                    deca
                    puls      b,y,pc

foldb               tst       <rx.i
                    beq       fb9
                    cmpb      #'a
                    blo       fb9
                    cmpb      #'z
                    bhi       fb9
                    subb      #$20
fb9                 rts

upper               cmpa      #'a
                    blo       up9
                    cmpa      #'z
                    bhi       up9
                    suba      #$20
up9                 rts
