* rdln.asm: read one line (it ends with LF, CR or CR LF) and leave the path
* just after it

* A = path, X = buffer, Y = its size - 1; returns a string without line end
rdln                pshs      a,x,y
                    lbsr      ttytyp
                    beq       rdn.scf
                    cmpb      #TY.RBF
                    beq       rdn.rbf

rdn.ch              ldy       #1
                    lda       ,s
                    os9       I$Read
                    bcs       rdn.eof
                    lda       ,x
                    cmpa      #C$LF
                    bne       rdn.ch2
                    cmpx      1,s
                    bne       rdn.end
                    tst       <rdcr
                    beq       rdn.end
                    clr       <rdcr
                    bra       rdn.ch
rdn.ch2             clr       <rdcr
                    cmpa      #C$CR
                    bne       rdn.ch3
                    sta       <rdcr
                    bra       rdn.ok
rdn.ch3             leax      1,x
                    bsr       rdn.left
                    bne       rdn.ch
                    bra       rdn.ok

rdn.scf             lda       ,s
                    os9       I$ReadLn
                    bcs       rdn.err
                    tfr       y,d
                    leax      d,x
                    cmpx      1,s
                    beq       rdn.ok
                    lda       -1,x
                    cmpa      #C$CR
                    bne       rdn.ok
                    leax      -1,x
                    bra       rdn.ok

rdn.end             clr       <rdcr
rdn.ok              clr       ,x
                    andcc     #^Carry
                    puls      a,x,y,pc
rdn.eof             cmpx      1,s
                    bne       rdn.ok
rdn.err             orcc      #Carry
                    puls      a,x,y,pc

* D, Z = the room left in the buffer
rdn.left            pshs      x
                    ldd       5,s
                    addd      7,s
                    subd      ,s++
                    rts

* a file: read up to the end of the sector, then seek back to the next line
rdn.rbf             pshs      x,u
                    lda       4,s
                    ldb       #SS.Pos
                    os9       I$GetStt
                    bcs       rdn.re
                    stx       <rdpos
                    tfr       u,d
                    std       <rdpos+2
                    puls      x,u
                    stx       <rdst
                    clra
                    negb
                    bne       rdn.r1
                    inca
rdn.r1              std       <rdcnt
                    bsr       rdn.left
                    cmpd      <rdcnt
                    bls       rdn.r2
                    ldd       <rdcnt
rdn.r2              tfr       d,y
                    lda       ,s
                    os9       I$Read
                    bcs       rdn.eof
                    tfr       y,d
                    leay      d,x
                    cmpx      1,s
                    bne       rdn.r3
                    lda       ,x
                    cmpa      #C$LF
                    bne       rdn.r3
                    tst       <rdcr
                    beq       rdn.r3
                    clr       <rdcr
                    leax      1,x
                    bsr       rdn.seek
                    ldx       1,s
                    bra       rdn.rbf
rdn.r3              clr       <rdcr
rdn.r4              pshs      y
                    cmpx      ,s++
                    bhs       rdn.r8
                    lda       ,x+
                    cmpa      #C$LF
                    beq       rdn.r6
                    cmpa      #C$CR
                    bne       rdn.r4
                    pshs      y
                    cmpx      ,s++
                    bhs       rdn.r5
                    lda       ,x
                    cmpa      #C$LF
                    bne       rdn.r6
                    clr       -1,x
                    leax      1,x
                    bra       rdn.r7
rdn.r5              sta       <rdcr
rdn.r6              clr       -1,x
rdn.r7              bsr       rdn.seek
                    andcc     #^Carry
                    puls      a,x,y,pc
rdn.r8              bsr       rdn.left
                    bne       rdn.rbf
                    lbra      rdn.ok
rdn.re              leas      4,s
                    lbra      rdn.err

* X = where to go on, Y = the end of what was read
rdn.seek            pshs      y
                    cmpx      ,s++
                    beq       rds9
                    pshs      u
                    tfr       x,d
                    subd      <rdst
                    addd      <rdpos+2
                    tfr       d,u
                    ldx       <rdpos
                    bcc       rds1
                    leax      1,x
rds1                lda       4,s
                    os9       I$Seek
                    puls      u
rds9                rts
