* opt.asm: options from a table

options             pshs      d,y
                    leax      argv,u
op.arg              ldy       ,x
                    beq       op.end
                    lda       ,y+
                    cmpa      #'-
                    bne       op.end
                    lda       ,y
                    beq       op.end
                    leax      2,x
                    dec       <argc
                    cmpa      #'-
                    bne       op.chr
                    tst       1,y
                    beq       op.end
                    bra       op.bad
op.chr              lda       ,y+
                    beq       op.arg
                    pshs      x
                    ldx       4,s
op.t1               ldb       ,x++
                    beq       op.bad1
                    pshs      a
                    eorb      ,s+
                    beq       op.flag
                    cmpb      #$80
                    bne       op.t1
                    ldb       -1,x
                    tfr       u,x
                    abx
                    tst       ,y
                    bne       op.oa1
                    ldy       [,s]
                    beq       op.bad1
                    ldd       ,s
                    addd      #2
                    std       ,s
                    dec       <argc
op.oa1              sty       ,x
                    puls      x
                    bra       op.arg
op.flag             ldb       -1,x
                    tfr       u,x
                    abx
                    inc       ,x
                    puls      x
                    bra       op.chr
op.end              andcc     #^Carry
                    puls      d,y,pc
op.bad1             puls      x
op.bad              leax      op.badm,pcr
                    lbsr      eb.start
                    lbsr      eb.str
                    lbsr      eb.chr
                    lbsr      eb.end
                    orcc      #Carry
                    puls      d,y,pc

op.badm             fcn       "bad option -"
