* str.asm: numbers and strings

utoa                pshs      d
                    std       <numtmp+2
                    clr       <numtmp
                    clr       <numtmp+1
                    bra       ultoa1

ultoa               pshs      d
                    ldd       ,x
                    std       <numtmp
                    ldd       2,x
                    std       <numtmp+2
ultoa1              leax      numbuf+NUMSZ-1,u
                    clr       ,x
ultoa2              clra
                    ldb       #32
ultoa3              asl       <numtmp+3
                    rol       <numtmp+2
                    rol       <numtmp+1
                    rol       <numtmp
                    rola
                    cmpa      #10
                    blo       ultoa4
                    suba      #10
                    inc       <numtmp+3
ultoa4              decb
                    bne       ultoa3
                    adda      #'0
                    sta       ,-x
                    ldd       <numtmp
                    bne       ultoa2
                    ldd       <numtmp+2
                    bne       ultoa2
                    puls      d,pc

putul               pshs      x
                    bsr       ultoa
                    bra       putn

putu                pshs      x
                    bsr       utoa
putn                pshs      d
                    bsr       strlen
                    negb
                    addb      <putw
                    ble       putn2
putn1               lda       #C$SPAC
                    lbsr      putc
                    decb
                    bne       putn1
putn2               lbsr      puts
                    puls      d,x,pc

strlen              pshs      x
                    ldd       #-1
strlen1             addd      #1
                    tst       ,x+
                    bne       strlen1
                    puls      x,pc

atou                pshs      y
                    ldy       #0
                    clr       ,-s
atou1               ldb       ,x
                    subb      #'0
                    blo       atou8
                    cmpb      #9
                    bhi       atou8
                    leax      1,x
                    inc       ,s
                    pshs      b
                    tfr       y,d
                    aslb
                    rola
                    bcs       atou.b1
                    pshs      d
                    aslb
                    rola
                    bcs       atou.b2
                    aslb
                    rola
                    bcs       atou.b2
                    addd      ,s++
                    bcs       atou.b1
                    addb      ,s+
                    adca      #0
                    bcs       atou.b0
                    tfr       d,y
                    bra       atou1
atou.b2             leas      2,s
atou.b1             leas      1,s
atou.b0             leas      1,s
                    puls      y
                    orcc      #Carry
                    rts
atou8               tfr       y,d
                    tst       ,s+
                    puls      y
                    beq       atou9
                    andcc     #^Carry
                    rts
atou9               orcc      #Carry
                    rts
