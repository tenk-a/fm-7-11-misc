* od: dump files

                    use       unixtools.inc

edition             set       1

ARGMAX              set       64
BSZ                 set       256

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
o.b                 rmb       1
o.c                 rmb       1
o.d                 rmb       1
o.o                 rmb       1
o.x                 rmb       1
o.uA                rmb       2
radix               rmb       1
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
line                rmb       17
                    rmb       150
size                equ       .

name                fcs       /od/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/path.asm
                    use       lib/opt.asm

opttab              fcb       'b,o.b
                    fcb       'c,o.c
                    fcb       'd,o.d
                    fcb       'o,o.o
                    fcb       'x,o.x
                    fcb       'A+$80,o.uA
                    fcb       0
hex                 fcc       "0123456789abcdef"
esctab              fcb       0,'0,7,'a,8,'b,9,'t,10,'n,11,'v,12,'f,13,'r,0

main                leay      opttab,pcr
                    lbsr      options
                    lbcs      main.e
                    sty       <args
                    leay      ,x
                    sty       <args
                    lda       #'o
                    sta       <radix
                    ldx       <o.uA
                    beq       main0
                    lda       ,x
                    sta       <radix
main0               lda       <o.b
                    ora       <o.c
                    ora       <o.d
                    ora       <o.x
                    bne       main0a
                    inc       <o.o
main0a              tst       <argc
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
main9               lbsr      address
                    lbsr      putnl
                    ldb       <status
                    rts
main.e              ldb       #EXIT_FAIL
                    rts

outln               lbsr      address
                    leax      line,u
                    ldb       <ln
                    clr       b,x
                    tst       <o.b
                    beq       ol2
                    clrb
ol1                 cmpb      <ln
                    bhs       ol9
                    lda       #C$SPAC
                    lbsr      putc
                    leax      line,u
                    lda       b,x
                    lbsr      oct3
                    incb
                    bra       ol1
ol2                 tst       <o.c
                    beq       ol4
                    clrb
ol3                 cmpb      <ln
                    bhs       ol9
                    leax      line,u
                    lda       b,x
                    lbsr      char
                    incb
                    bra       ol3
ol4                 clrb
ol5                 cmpb      <ln
                    bhs       ol9
                    lda       #C$SPAC
                    lbsr      putc
                    leax      line,u
                    abx
                    pshs      b
                    ldd       ,x
                    tst       <o.x
                    bne       ol6
                    tst       <o.d
                    bne       ol7
                    lbsr      oct6
                    bra       ol8
ol6                 lbsr      hexw
                    bra       ol8
ol7                 pshs      a
                    lda       #5
                    sta       <putw
                    puls      a
                    lbsr      putu
ol8                 puls      b
                    addb      #2
                    bra       ol5
ol9                 lbsr      putnl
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

address             lda       <radix
                    cmpa      #'n
                    beq       ad9
                    cmpa      #'x
                    bne       ad1
                    lda       #'0
                    lbsr      putc
                    lda       addr+1,u
                    lbsr      hex2
                    ldd       addr+2,u
                    lbra      hexw
ad1                 cmpa      #'d
                    bne       ad2
                    lda       #7
                    sta       <putw
                    leax      addr,u
                    lbra      putul
ad2                 ldd       addr+2,u
                    pshs      d
                    ldb       addr+1,u
                    andb      #$1F
                    pshs      b
                    ldb       #3
ad2a                asl       2,s
                    rol       1,s
                    rol       ,s
                    decb
                    bne       ad2a
                    ldb       #7
ad3                 pshs      b
                    clra
                    ldb       #3
ad4                 asl       3,s
                    rol       2,s
                    rol       1,s
                    rola
                    decb
                    bne       ad4
                    adda      #'0
                    lbsr      putc
                    puls      b
                    decb
                    bne       ad3
                    leas      3,s
ad9                 rts

oct3                pshs      a,b
                    tfr       a,b
                    lsrb
                    lsrb
                    lsrb
                    lsrb
                    lsrb
                    lsrb
                    addb      #'0
                    exg       a,b
                    lbsr      putc
                    exg       a,b
                    tfr       a,b
                    lsrb
                    lsrb
                    lsrb
                    andb      #7
                    addb      #'0
                    exg       a,b
                    lbsr      putc
                    exg       a,b
                    anda      #7
                    adda      #'0
                    lbsr      putc
                    puls      a,b,pc

oct6                pshs      d
                    lda       ,s
                    rola
                    lda       #'0
                    adca      #0
                    lbsr      putc
                    asl       1,s
                    rol       ,s
                    ldb       #5
oc1                 pshs      b
                    clra
                    ldb       #3
oc2                 asl       2,s
                    rol       1,s
                    rola
                    decb
                    bne       oc2
                    adda      #'0
                    lbsr      putc
                    puls      b
                    decb
                    bne       oc1
                    puls      d,pc

hexw                pshs      b
                    bsr       hex2
                    puls      a
hex2                pshs      a,b,x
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

char                pshs      a,b,x
                    leax      esctab,pcr
ch1                 ldb       ,x++
                    cmpb      ,s
                    beq       ch.esc
                    tst       ,x
                    bne       ch1
                    cmpa      #C$SPAC
                    blo       ch.oct
                    cmpa      #$7E
                    bhi       ch.oct
                    pshs      a
                    lda       #C$SPAC
                    lbsr      putc
                    lbsr      putc
                    lbsr      putc
                    puls      a
                    lbsr      putc
                    puls      a,b,x,pc
ch.esc              lda       #C$SPAC
                    lbsr      putc
                    lbsr      putc
                    lda       #'\
                    lbsr      putc
                    lda       -1,x
                    lbsr      putc
                    puls      a,b,x,pc
ch.oct              pshs      a
                    lda       #C$SPAC
                    lbsr      putc
                    puls      a
                    lbsr      oct3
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
                    ldx       #0
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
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

                    emod
eom                 equ       *
                    end
