* cmp: compare two files byte by byte

                    use       unixtools.inc

edition             set       1

ARGMAX              set       6
BSZ                 set       256

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
o.l                 rmb       1
o.s                 rmb       1
status              rmb       1
p1                  rmb       1
p2                  rmb       1
n1                  rmb       2
n2                  rmb       2
i1                  rmb       2
i2                  rmb       2
f1                  rmb       2
f2                  rmb       2
byte                rmb       4
line                rmb       4
lastcr              rmb       1
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
b1                  rmb       BSZ
b2                  rmb       BSZ
                    rmb       150
size                equ       .

name                fcs       /cmp/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/path.asm
                    use       lib/opt.asm

opttab              fcb       'l,o.l
                    fcb       's,o.s
                    fcb       0
differ              fcn       " differ: byte "
lnm                 fcn       ", line "
eofon               fcn       "EOF on "
after               fcn       " after byte "

main                leay      opttab,pcr
                    lbsr      options
                    lbcs      main.e
                    lda       <argc
                    cmpa      #2
                    lbne      main.e
                    ldd       ,x
                    std       <f1
                    ldd       2,x
                    std       <f2
                    ldx       <f1
                    lbsr      open
                    lbcs      main.e
                    sta       <p1
                    ldx       <f2
                    lbsr      open
                    lbcs      main.e
                    sta       <p2
                    ldd       #1
                    std       <line+2
main1               leax      byte,u
                    lbsr      inc4
                    bsr       get1
                    pshs      cc,a
                    bsr       get2
                    bcs       main.e2
                    puls      cc,b
                    bcs       main.e1
                    pshs      a
                    cmpb      ,s+
                    beq       main3
                    pshs      a
                    lda       #1
                    sta       <status
                    puls      a
                    tst       <o.s
                    bne       main9
                    tst       <o.l
                    bne       main.l
                    ldx       <f1
                    lbsr      puts
                    lda       #C$SPAC
                    lbsr      putc
                    ldx       <f2
                    lbsr      puts
                    leax      differ,pcr
                    lbsr      puts
                    clr       <putw
                    leax      byte,u
                    lbsr      putul
                    leax      lnm,pcr
                    lbsr      puts
                    leax      line,u
                    lbsr      putul
                    lbsr      putnl
                    bra       main9
main.l              pshs      a,b
                    clr       <putw
                    leax      byte,u
                    lbsr      putul
                    ldb       1,s
                    bsr       oct
                    ldb       ,s
                    bsr       oct
                    lbsr      putnl
                    puls      a,b
main3               lda       <lastcr
                    clr       <lastcr
                    cmpb      #C$LF
                    bne       main3a
                    tsta
                    bne       main1
                    bra       main3b
main3a              cmpb      #C$CR
                    lbne      main1
                    stb       <lastcr
main3b              leax      line,u
                    lbsr      inc4
                    lbra      main1
main.e2             puls      cc,a
                    bcs       main9
                    ldx       <f2
                    bra       main.eof
main.e1             ldx       <f1
main.eof            lda       #1
                    sta       <status
                    tst       <o.s
                    bne       main9
                    pshs      x
                    leax      eofon,pcr
                    lbsr      eb.start
                    lbsr      eb.str
                    puls      x
                    lbsr      eb.str
                    leax      after,pcr
                    lbsr      eb.str
                    leax      byte,u
                    lbsr      dec4
                    lbsr      ultoa
                    lbsr      eb.str
                    lbsr      eb.end
main9               ldb       <status
                    rts
main.e              ldb       #2
                    rts

oct                 lda       #C$SPAC
                    lbsr      putc
                    tfr       b,a
                    lsra
                    lsra
                    lsra
                    lsra
                    lsra
                    lsra
                    adda      #'0
                    lbsr      putc
                    tfr       b,a
                    lsra
                    lsra
                    lsra
                    anda      #7
                    adda      #'0
                    lbsr      putc
                    tfr       b,a
                    anda      #7
                    adda      #'0
                    lbra      putc

get1                pshs      x,y
                    leax      b1,u
                    ldd       <i1
                    cmpd      <n1
                    blo       g1a
                    lda       <p1
                    ldy       #BSZ
                    os9       I$Read
                    bcs       g.end
                    sty       <n1
                    ldd       #0
                    std       <i1
g1a                 lda       d,x
                    pshs      a
                    ldd       <i1
                    addd      #1
                    std       <i1
                    puls      a
                    andcc     #^Carry
                    puls      x,y,pc
get2                pshs      x,y
                    leax      b2,u
                    ldd       <i2
                    cmpd      <n2
                    blo       g2a
                    lda       <p2
                    ldy       #BSZ
                    os9       I$Read
                    bcs       g.end
                    sty       <n2
                    ldd       #0
                    std       <i2
g2a                 lda       d,x
                    pshs      a
                    ldd       <i2
                    addd      #1
                    std       <i2
                    puls      a
                    andcc     #^Carry
                    puls      x,y,pc
g.end               orcc      #Carry
                    puls      x,y,pc

open                lda       ,x
                    cmpa      #'-
                    bne       op1
                    tst       1,x
                    bne       op1
                    clra
                    rts
op1                 pshs      x
                    leay      pathbuf,u
                    lbsr      fixpath
                    lda       #READ.
                    os9       I$Open
                    puls      x
                    bcc       op9
                    lbsr      perr
                    orcc      #Carry
op9                 rts

inc4                inc       3,x
                    bne       i49
                    inc       2,x
                    bne       i49
                    inc       1,x
                    bne       i49
                    inc       ,x
i49                 rts
dec4                ldd       2,x
                    subd      #1
                    std       2,x
                    ldd       ,x
                    sbcb      #0
                    sbca      #0
                    std       ,x
                    rts

                    emod
eom                 equ       *
                    end
