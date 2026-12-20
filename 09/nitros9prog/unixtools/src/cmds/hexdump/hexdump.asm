* hexdump: bytes in hex and as characters

                    use       unixtools.inc

edition             set       1

ARGMAX              set       64
BSZ                 set       256

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/errvar.asm
o.uC                rmb       1
status              rmb       1
inp                 rmb       1
bn                  rmb       2
bi                  rmb       2
addr                rmb       4
ln                  rmb       1
args                rmb       2
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
buf                 rmb       BSZ
line                rmb       16
                    rmb       150
size                equ       .

name                fcs       /hexdump/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/err.asm
                    use       lib/path.asm
                    use       lib/opt.asm

opttab              fcb       'C,o.uC
                    fcb       0
hex                 fcc       "0123456789abcdef"

main                leay      opttab,pcr
                    lbsr      options
                    lbcs      main.e
                    leay      ,x
                    sty       <args
                    tst       <argc
                    bne       main1
                    clr       <inp
                    bra       main2
main1               lbsr      nextf
                    bcs       main8
main2               lbsr      getb
                    bcs       main8
                    ldb       <ln
                    leax      line,u
                    abx
                    sta       ,x
                    inc       <ln
                    lda       <ln
                    cmpa      #16
                    blo       main2
                    lbsr      outln
                    bra       main2
main8               tst       <ln
                    beq       main9
                    lbsr      outln
main9               leax      addr,u
                    lbsr      hex4
                    lbsr      putnl
                    ldb       <status
                    rts
main.e              ldb       #EXIT_FAIL
                    rts

outln               leax      addr,u
                    lbsr      hex4
                    lda       #C$SPAC
                    lbsr      putc
                    clrb
ol1                 lda       #C$SPAC
                    lbsr      putc
                    cmpb      #8
                    bne       ol2
                    lbsr      putc
ol2                 cmpb      <ln
                    bhs       ol3
                    leax      line,u
                    lda       b,x
                    lbsr      hex1
                    bra       ol4
ol3                 lda       #C$SPAC
                    lbsr      putc
                    lbsr      putc
ol4                 incb
                    cmpb      #16
                    blo       ol1
                    lda       #C$SPAC
                    lbsr      putc
                    lbsr      putc
                    lda       #'|
                    lbsr      putc
                    clrb
ol5                 cmpb      <ln
                    bhs       ol7
                    leax      line,u
                    lda       b,x
                    cmpa      #C$SPAC
                    blo       ol6
                    cmpa      #$7E
                    bls       ol6a
ol6                 lda       #'.
ol6a                lbsr      putc
                    incb
                    bra       ol5
ol7                 lda       #'|
                    lbsr      putc
                    lbsr      putnl
                    ldb       <ln
                    clra
                    addd      addr+2,u
                    std       addr+2,u
                    ldd       addr,u
                    adcb      #0
                    adca      #0
                    std       addr,u
                    clr       <ln
                    rts

hex4                ldb       #4
hx1                 lda       ,x+
                    bsr       hex1
                    decb
                    bne       hx1
                    rts
hex1                pshs      a,b,x
                    leax      hex,pcr
                    tfr       a,b
                    lsrb
                    lsrb
                    lsrb
                    lsrb
                    lda       b,x
                    lbsr      putc
                    ldb       ,s
                    andb      #15
                    lda       b,x
                    lbsr      putc
                    puls      a,b,x,pc

getb                ldd       <bi
                    cmpd      <bn
                    blo       gb2
gb1                 leax      buf,u
                    ldy       #BSZ
                    lda       <inp
                    os9       I$Read
                    bcc       gb1a
                    cmpb      #E$EOF
                    beq       gb.next
                    lbsr      perr0
                    bra       gb.next
gb1a                sty       <bn
                    ldd       #0
                    std       <bi
gb2                 leax      buf,u
                    lda       d,x
                    ldx       <bi
                    leax      1,x
                    stx       <bi
                    andcc     #^Carry
                    rts
gb.next             tst       <argc
                    beq       gb.end
                    lda       <inp
                    beq       gb3
                    os9       I$Close
gb3                 bsr       nextf
                    bcc       gb1
gb.end              orcc      #Carry
                    rts

nextf               ldx       [args,u]
                    beq       nf.end
                    ldd       <args
                    addd      #2
                    std       <args
                    lda       ,x
                    cmpa      #'-
                    bne       nf1
                    tst       1,x
                    bne       nf1
                    clr       <inp
                    bra       nf9
nf1                 pshs      x
                    leay      pathbuf,u
                    lbsr      fixpath
                    lda       #READ.
                    os9       I$Open
                    puls      x
                    bcc       nf2
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
                    bra       nextf
nf2                 sta       <inp
nf9                 ldd       #0
                    std       <bn
                    std       <bi
                    andcc     #^Carry
                    rts
nf.end              orcc      #Carry
                    rts
perr0               ldx       #0
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
                    rts

                    emod
eom                 equ       *
                    end
