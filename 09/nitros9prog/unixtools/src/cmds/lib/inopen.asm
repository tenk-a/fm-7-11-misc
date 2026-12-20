* inopen.asm: open an input for in.asm

openin              pshs      x,y
                    lbsr      inreset
                    lda       ,x
                    cmpa      #'-
                    bne       oi1
                    tst       1,x
                    bne       oi1
                    clr       <inpath
                    bra       oi9
oi1                 leay      pathbuf,u
                    lbsr      fixpath
                    lda       #READ.
                    os9       I$Open
                    bcs       oi.e
                    sta       <inpath
oi9                 andcc     #^Carry
oi.e                puls      x,y,pc

closein             lda       <inpath
                    beq       ci9
                    os9       I$Close
                    clr       <inpath
ci9                 rts
