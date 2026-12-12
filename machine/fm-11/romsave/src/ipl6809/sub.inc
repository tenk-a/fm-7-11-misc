subhalt             ldb       #8
sh1                 ldy       #0
sh2                 tst       >SUBCTL
                    bpl       sh3
                    leay      -1,y
                    bne       sh2
                    decb
                    bne       sh1
                    bra       sh9
sh3                 lda       #$80
                    sta       >SUBCTL
                    ldb       #8
sh4                 ldy       #0
sh5                 tst       >SUBCTL
                    bmi       sh6
                    leay      -1,y
                    bne       sh5
                    decb
                    bne       sh4
                    clr       >SUBCTL
sh9                 orcc      #1
                    rts
sh6                 andcc     #$FE
                    rts

puts                ldb       ,x+
subsend             pshs      b,x
                    bsr       subhalt
                    puls      b,x
                    bcs       ss9
                    ldy       #SHRAM
                    clr       ,y+
                    clr       ,y+
ss1                 lda       ,x+
                    sta       ,y+
                    decb
                    bne       ss1
                    clr       >SUBCTL
                    andcc     #$FE
ss9                 rts
