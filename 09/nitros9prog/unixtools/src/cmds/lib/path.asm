* path.asm: Unix path names to OS-9 path names

fixpath             pshs      d,y
                    lda       ,x
                    cmpa      #'/
                    bne       fp.ok
                    lda       1,x
                    beq       fp.root
                    cmpa      #'a
                    blo       fp.ok
                    cmpa      #'z
                    bhi       fp.ok
                    ldd       1,x
                    cmpd      #"de
                    bne       fp.dd
                    ldd       3,x
                    cmpd      #"v/
                    bne       fp.add
                    leax      4,x
                    ldd       1,x
                    cmpd      #"nu
                    bne       fp.ok
                    ldd       3,x
                    cmpd      #"ll
                    bne       fp.ok
                    tst       5,x
                    bne       fp.ok
                    leax      fp.nil,pcr
                    bra       fp.ok
fp.dd               cmpd      #"dd
                    bne       fp.add
                    lda       3,x
                    beq       fp.ok
                    cmpa      #'/
                    beq       fp.ok
fp.add              ldd       #"/d
                    std       ,y++
                    lda       #'d
                    sta       ,y+
                    ldb       #PATHMAX-4
fp.cp               lda       ,x+
                    sta       ,y+
                    beq       fp.cp9
                    decb
                    bne       fp.cp
                    clr       ,y
fp.cp9              ldx       2,s
fp.ok               puls      d,y,pc
fp.root             leax      fp.ddn,pcr
                    bra       fp.ok
fp.ddn              fcn       "/dd"
fp.nil              fcn       "/nil"
