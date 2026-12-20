* pwd: print the working directory

                    use       unixtools.inc

edition             set       1

ARGMAX              set       4

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
                    use       lib/dirvar.asm
o.uL                rmb       1
o.uP                rmb       1
cur                 rmb       3
par                 rmb       3
want                rmb       3
found               rmb       1
relend              rmb       2
outp                rmb       2
                    use       lib/bufs.asm
rel                 rmb       PATHMAX
pwdbuf              rmb       PATHMAX
dent                rmb       DE.SZ
devnm               rmb       32
                    rmb       150
size                equ       .

name                fcs       /pwd/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/opt.asm
                    use       lib/dir.asm

opttab              fcb       'L,o.uL
                    fcb       'P,o.uP
                    fcb       0

main                leay      opttab,pcr
                    lbsr      options
                    bcs       main.e
                    leax      pwdbuf+PATHMAX-1,u
                    clr       ,x
                    stx       <outp
                    leax      rel,u
                    ldd       #$2E00
                    std       ,x
                    leax      1,x
                    stx       <relend
                    lda       #$FF
                    sta       <want
                    lbsr      scan
                    bcs       main.err
                    leax      devnm,u
                    ldb       #SS.DevNm
                    os9       I$GetStt
                    pshs      cc,b
                    os9       I$Close
                    puls      cc,b
                    bcs       main.err
main1               ldd       <cur
                    cmpd      <par
                    bne       main2
                    lda       <cur+2
                    cmpa      <par+2
                    beq       main5
main2               ldd       <cur
                    std       <want
                    lda       <cur+2
                    sta       <want+2
                    ldx       <relend
                    leay      rel+1,u
                    pshs      y
                    cmpx      ,s++
                    bne       main3
                    leax      -1,x
                    bra       main4
main3               lda       #'/
                    sta       ,x+
main4               leay      rel+PATHMAX-4,u
                    pshs      y
                    cmpx      ,s++
                    bhs       main.long
                    ldd       #"..
                    std       ,x++
                    clr       ,x
                    stx       <relend
                    bsr       scan
                    bcs       main.err
                    os9       I$Close
                    tst       <found
                    bne       main1
                    ldb       #E$PNNF
                    bra       main.err
main.long           ldb       #E$BPNam
main.err            ldx       #0
                    lbsr      perr
main.e              ldb       #EXIT_FAIL
                    rts
main5               leax      devnm,u
                    lda       ,x
                    anda      #$DF
                    cmpa      #'D
                    bne       main5x
                    lda       1,x
                    anda      #$DF
                    cmpa      #'D+$80
                    beq       main6
main5x
                    lda       #'/
                    lbsr      putc
main5a              lda       ,x+
                    bmi       main5b
                    lbsr      putc
                    bra       main5a
main5b              anda      #$7F
                    lbsr      putc
                    bra       main7
main6               ldx       <outp
                    tst       ,x
                    bne       main7
                    lda       #'/
                    lbsr      putc
main7               ldx       <outp
                    lbsr      puts
                    lbsr      putnl
                    clrb
                    rts

scan                clr       <found
                    leax      rel,u
                    lda       #DIR.+READ.
                    os9       I$Open
                    bcs       scan9
                    pshs      a
scan1               lda       ,s
                    leax      dent,u
                    lbsr      readdir
                    bcs       scan8
                    ldd       ,x
                    cmpd      #$2E00
                    beq       scan.d
                    cmpd      #"..
                    bne       scan2
                    tst       2,x
                    bne       scan2
                    ldd       DE.LSN,x
                    std       <par
                    lda       DE.LSN+2,x
                    sta       <par+2
                    bra       scan1
scan.d              ldd       DE.LSN,x
                    std       <cur
                    lda       DE.LSN+2,x
                    sta       <cur+2
                    bra       scan1
scan2               ldd       DE.LSN,x
                    cmpd      <want
                    bne       scan1
                    lda       DE.LSN+2,x
                    cmpa      <want+2
                    bne       scan1
                    inc       <found
                    lbsr      strlen
                    addd      #1
                    pshs      d
                    ldd       <outp
                    subd      ,s++
                    tfr       d,y
                    pshs      y
                    leay      pwdbuf,u
                    cmpy      ,s
                    puls      y
                    bhi       scan1
                    sty       <outp
                    lda       #'/
                    sta       ,y+
scan3               lda       ,x+
                    beq       scan1
                    sta       ,y+
                    bra       scan3
scan8               cmpb      #E$EOF
                    bne       scan.e
                    puls      a
                    andcc     #^Carry
                    rts
scan.e              puls      a
                    pshs      b
                    os9       I$Close
                    puls      b
                    orcc      #Carry
scan9               rts

                    emod
eom                 equ       *
                    end
