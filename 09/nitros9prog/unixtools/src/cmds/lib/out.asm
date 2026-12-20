* out.asm: buffered standard output; a line ends with LF in files and pipes
* and is turned into CR for a terminal (SCF)

putc                pshs      b,x
                    leax      outbuf,u
                    ldb       <outn
                    abx
                    sta       ,x
                    incb
                    stb       <outn
                    cmpb      #OUTSZ
                    bhs       putc.fl
                    cmpa      #NL
                    bne       putc9
                    bsr       outtyp
                    bne       putc9
putc.fl             bsr       flush
putc9               puls      b,x,pc

putnl               pshs      a
                    lda       #NL
                    bsr       putc
                    puls      a,pc

puts                pshs      a
puts1               lda       ,x+
                    beq       puts9
                    bsr       putc
                    bra       puts1
puts9               puls      a,pc

flush               pshs      d,x,y
                    ldb       <outn
                    beq       flush9
                    bsr       outtyp
                    bne       flush0
                    bsr       tocr
                    ldb       <outn
                    beq       flush9
flush0              clra
                    leax      outbuf,u
                    pshs      d
flush1              ldy       ,s
                    lda       #STDOUT
                    bsr       outtyp
                    bne       flush2
                    os9       I$WritLn
                    bra       flush3
flush2              os9       I$Write
flush3              bcs       flush.err
                    cmpy      #0
                    beq       flush8
                    tfr       y,d
                    leax      d,x
                    pshs      y
                    ldd       2,s
                    subd      ,s++
                    std       ,s
                    bne       flush1
flush8              leas      2,s
                    clr       <outn
flush9              puls      d,x,y,pc
flush.err           clr       <outn
                    os9       F$Exit

outtyp              pshs      d
                    ldb       <outt
                    bne       ott1
                    lda       #STDOUT
                    bsr       ttytyp
                    stb       <outt
ott1                cmpb      #TY.SCF
                    puls      d,pc

tocr                leax      outbuf,u
                    leay      ,x
tcr1                lda       ,x+
                    cmpa      #C$LF
                    bne       tcr2
                    lda       <outcr
                    clr       <outcr
                    tsta
                    bne       tcr4
                    lda       #C$CR
                    bra       tcr3
tcr2                clr       <outcr
                    cmpa      #C$CR
                    bne       tcr3
                    sta       <outcr
tcr3                sta       ,y+
tcr4                decb
                    bne       tcr1
                    pshs      u
                    tfr       y,d
                    subd      ,s++
                    subd      #outbuf
                    stb       <outn
                    rts

* A = path; returns B = TY.xxx, Z set for a terminal
ttytyp              pshs      a,x
                    leas      -32,s
                    leax      ,s
                    ldb       #SS.Opt
                    os9       I$GetStt
                    ldb       #TY.ELSE
                    bcs       tty9
                    lda       ,s
                    cmpa      #DT.RBF
                    bne       tty1
                    ldb       #TY.RBF
tty1                cmpa      #DT.SCF
                    bne       tty9
                    ldb       #TY.SCF
tty9                leas      32,s
                    cmpb      #TY.SCF
                    puls      a,x,pc

* write Y bytes at X to path A; the last byte becomes the line end
wreol               pshs      d,x,y
                    tfr       y,d
                    leay      d,x
                    lda       ,s
                    bsr       ttytyp
                    bne       wre1
                    lda       #C$CR
                    sta       -1,y
                    puls      d,x,y
                    os9       I$WritLn
                    rts
wre1                lda       #NL
                    sta       -1,y
                    puls      d,x,y
                    os9       I$Write
                    rts
