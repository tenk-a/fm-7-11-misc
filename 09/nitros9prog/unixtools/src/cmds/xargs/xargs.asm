* xargs: run a command with the words of the standard input

                    use       unixtools.inc

edition             set       1

ARGMAX              set       24
INSZ                set       255
LMAX                set       200

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/invar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
o.n                 rmb       2
maxw                rmb       2
nw                  rmb       2
lp                  rmb       2
cmdend              rmb       2
status              rmb       1
eof                 rmb       1
                    use       lib/bufs.asm
line                rmb       LMAX+64
word                rmb       128
par                 rmb       LMAX+80
                    rmb       150
size                equ       .

name                fcs       /xargs/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/in.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/opt.asm

opttab              fcb       'n+$80,o.n
                    fcb       0
echon               fcn       "echo"
shname              fcn       "sh"

main                leay      opttab,pcr
                    lbsr      options
                    lbcs      main.e
                    leay      ,x
                    ldx       <o.n
                    beq       main1
                    lbsr      atou
                    lbcs      main.e
                    std       <maxw
main1               leax      line,u
                    stx       <lp
                    ldx       ,y
                    bne       main2
                    leax      echon,pcr
                    bsr       addq
                    bra       main3
main2               ldx       ,y++
                    beq       main3
                    bsr       addq
                    bra       main2
main3               ldx       <lp
                    stx       <cmdend
                    clr       <inpath
                    lbsr      inreset
main4               lbsr      getword
                    bcs       main8
                    ldd       <lp
                    pshs      d
                    leax      word,u
                    lbsr      strlen
                    addd      ,s++
                    pshs      d
                    leax      line+LMAX,u
                    cmpx      ,s++
                    bhs       main5
                    lbsr      run
main5               leax      word,u
                    bsr       addq
                    ldd       <nw
                    addd      #1
                    std       <nw
                    ldd       <maxw
                    beq       main4
                    cmpd      <nw
                    bhi       main4
                    lbsr      run
                    bra       main4
main8               ldd       <nw
                    beq       main9
                    lbsr      run
main9               ldb       <status
                    rts
main.e              ldb       #EXIT_FAIL
                    rts

addq                pshs      x,y
                    ldy       <lp
                    pshs      x
                    leax      line,u
                    cmpx      <lp
                    puls      x
                    beq       aq1
                    lda       #C$SPAC
                    sta       ,y+
aq1                 lda       #''
                    sta       ,y+
aq2                 lda       ,x+
                    beq       aq4
                    cmpa      #''
                    bne       aq3
                    sta       ,y+
                    lda       #'\
                    sta       ,y+
                    lda       #''
                    sta       ,y+
aq3                 sta       ,y+
                    bra       aq2
aq4                 lda       #''
                    sta       ,y+
                    clr       ,y
                    sty       <lp
                    puls      x,y,pc

getword             tst       <eof
                    bne       gw.end
gw1                 lbsr      getc
                    bcs       gw.end
                    bsr       blank
                    beq       gw1
                    leax      word,u
gw2                 pshs      x
                    leay      word+126,u
                    cmpy      ,s
                    puls      x
                    bls       gw3
                    sta       ,x+
gw3                 lbsr      getc
                    bcs       gw8
                    bsr       blank
                    bne       gw2
                    bra       gw9
gw8                 inc       <eof
gw9                 clr       ,x
                    andcc     #^Carry
                    rts
gw.end              inc       <eof
                    orcc      #Carry
                    rts
blank               cmpa      #C$SPAC
                    beq       bl9
                    cmpa      #9
                    beq       bl9
                    cmpa      #C$CR
                    beq       bl9
                    cmpa      #C$LF
bl9                 rts

run                 leay      par,u
                    ldd       #"-c
                    std       ,y++
                    ldd       #C$SPAC*256+'"
                    std       ,y++
                    leax      line,u
rn1                 lda       ,x+
                    beq       rn2
                    cmpa      #'"
                    beq       rn1e
                    cmpa      #'\
                    beq       rn1e
                    cmpa      #'$
                    bne       rn1s
rn1e                ldb       #'\
                    stb       ,y+
rn1s                sta       ,y+
                    bra       rn1
rn2                 ldd       #'"*256+C$CR
                    std       ,y++
                    tfr       y,d
                    pshs      d
                    leax      par,u
                    pshs      x
                    subd      ,s++
                    tfr       d,y
                    leas      2,s
                    lbsr      flush
                    pshs      u
                    leax      shname,pcr
                    leau      par,u
                    clra
                    clrb
                    os9       F$Fork
                    puls      u
                    bcs       rn.err
                    pshs      a
rn3                 os9       F$Wait
                    bcs       rn4
                    cmpa      ,s
                    bne       rn3
                    tstb
                    beq       rn4
                    lda       #EXIT_FAIL
                    sta       <status
rn4                 leas      1,s
                    bra       rn9
rn.err              ldx       #0
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
rn9                 ldx       <cmdend
                    stx       <lp
                    clr       ,x
                    ldd       #0
                    std       <nw
                    rts

                    emod
eom                 equ       *
                    end
