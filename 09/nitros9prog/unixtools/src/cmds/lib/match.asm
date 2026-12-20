* match.asm: file name patterns (sh, find)

match               pshs      x,y
mt1                 lda       ,y
                    beq       mt.end
                    cmpa      #'*
                    beq       mt.star
                    tst       ,x
                    beq       mt.no
                    cmpa      #'?
                    beq       mt.one
                    cmpa      #'[
                    beq       mt.set
                    bsr       mupper
                    pshs      a
                    lda       ,x
                    bsr       mupper
                    cmpa      ,s+
                    bne       mt.no
mt.one              leax      1,x
                    leay      1,y
                    bra       mt1
mt.end              tst       ,x
                    puls      x,y,pc
mt.star             leay      1,y
mt.s1               bsr       match
                    beq       mt.yes
                    tst       ,x+
                    bne       mt.s1
mt.no               lda       #1
                    puls      x,y,pc
mt.yes              clra
                    puls      x,y,pc
mt.set              leay      1,y
                    clrb
                    lda       ,y
                    cmpa      #'!
                    bne       mt.s2
                    incb
                    leay      1,y
mt.s2               lda       ,x
                    bsr       mupper
                    pshs      a,b
                    clr       ,-s
mt.s3               lda       ,y+
                    beq       mt.sno
                    cmpa      #']
                    beq       mt.s6
                    bsr       mupper
                    pshs      a
                    lda       ,y
                    cmpa      #'-
                    bne       mt.s4
                    lda       1,y
                    beq       mt.s4
                    cmpa      #']
                    beq       mt.s4
                    leay      2,y
                    bsr       mupper
                    pshs      a
                    lda       3,s
                    cmpa      1,s
                    blo       mt.s5a
                    cmpa      ,s
                    bhi       mt.s5a
                    inc       2,s
mt.s5a              leas      2,s
                    bra       mt.s3
mt.s4               lda       2,s
                    cmpa      ,s+
                    bne       mt.s3
                    inc       ,s
                    bra       mt.s3
mt.s6               lda       ,s
                    beq       mt.s7
                    lda       #1
mt.s7               eora      2,s
                    leas      3,s
                    beq       mt.no
                    leax      1,x
                    bra       mt1
mt.sno              leas      3,s
                    bra       mt.no

mupper              equ       *
                    ifdef     MATCHC
                    tst       <mexact
                    bne       up9
                    endc
                    cmpa      #'a
                    blo       up9
                    cmpa      #'z
                    bhi       up9
                    suba      #$20
up9                 rts
