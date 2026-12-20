* in.asm: buffered input; on a terminal (SCF) the CR of the line becomes NL

inreset             clr       <inn
                    clr       <inp
                    clr       <inlcr
                    clr       <intty
                    rts

* read a block into inbuf; returns X = inbuf, Y = its length
fill                leax      inbuf,u
                    ldy       #INSZ
                    lda       <inpath
                    os9       I$ReadLn
                    bcs       fl9
                    ldb       <intty
                    bne       fl1
                    lda       <inpath
                    lbsr      ttytyp
                    stb       <intty
fl1                 cmpb      #TY.SCF
                    bne       fl8
                    tfr       y,d
                    leax      d,x
                    lda       -1,x
                    cmpa      #C$CR
                    bne       fl7
                    lda       #NL
                    sta       -1,x
fl7                 leax      inbuf,u
fl8                 andcc     #^Carry
fl9                 rts

getc                pshs      b,x,y
                    ldb       <inp
                    cmpb      <inn
                    blo       getc5
                    bsr       fill
                    bcs       getc.err
                    tfr       y,d
                    stb       <inn
                    ldb       #E$EOF
                    tst       <inn
                    beq       getc.err
                    clrb
getc5               leax      inbuf,u
                    abx
                    lda       ,x
                    incb
                    stb       <inp
                    clrb
                    puls      b,x,y,pc
getc.err            clr       <inn
                    clr       <inp
                    stb       ,s
                    orcc      #Carry
                    puls      b,x,y,pc

getct               bsr       getc
                    bcs       gct9
                    cmpa      #C$LF
                    bne       gct1
                    tst       <inlcr
                    beq       gct2
                    clr       <inlcr
                    bra       getct
gct1                cmpa      #C$CR
                    bne       gct3
                    ldb       #1
                    stb       <inlcr
                    lda       #NL
                    bra       gct8
gct2                lda       #NL
                    bra       gct8
gct3                clr       <inlcr
gct8                andcc     #^Carry
gct9                rts

getline             pshs      d,x,y
                    leay      d,x
                    leay      -1,y
                    pshs      y
                    clr       ,-s
gtl1                bsr       getct
                    bcs       gtl.end
                    ldb       #1
                    stb       ,s
                    cmpa      #NL
                    beq       gtl9
                    cmpx      1,s
                    bhs       gtl1
                    sta       ,x+
                    bra       gtl1
gtl.end             tst       ,s
                    bne       gtl9
                    stb       4,s
                    leas      3,s
                    orcc      #Carry
                    puls      d,x,y,pc
gtl9                clr       ,x
                    leas      3,s
                    andcc     #^Carry
                    puls      d,x,y,pc
