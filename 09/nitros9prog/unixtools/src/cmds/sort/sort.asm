* sort: sort lines

                    use       unixtools.inc

edition             set       1

ARGMAX              set       64
INSZ                set       255
LINESZ              set       256
TEXTSZ              set       12288
MAXL                set       1000

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/invar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
o.r                 rmb       1
o.n                 rmb       1
o.u                 rmb       1
o.f                 rmb       1
status              rmb       1
nlines              rmb       2
next                rmb       2
gap                 rmb       2
i                   rmb       2
j                   rmb       2
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
text                rmb       TEXTSZ
lines               rmb       2*MAXL
                    rmb       200
size                equ       .

name                fcs       /sort/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/in.asm
                    use       lib/inopen.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/path.asm
                    use       lib/opt.asm

opttab              fcb       'r,o.r
                    fcb       'n,o.n
                    fcb       'u,o.u
                    fcb       'f,o.f
                    fcb       0
dash                fcn       "-"

main                leay      opttab,pcr
                    lbsr      options
                    lbcs      main.e
                    leay      ,x
                    leax      text,u
                    stx       <next
                    tst       <argc
                    bne       main1
                    leax      dash,pcr
                    bsr       readf
                    bcs       main.full
                    bra       main2
main1               ldx       ,y++
                    beq       main2
                    bsr       readf
                    bcs       main.full
                    bra       main1
main2               lbsr      shell
                    ldx       #0
main3               cmpx      <nlines
                    bhs       main9
                    pshs      x
                    tfr       x,d
                    tst       <o.u
                    beq       main4
                    tstb
                    bne       main3a
                    tsta
                    beq       main4
main3a              lbsr      lineat
                    pshs      y
                    ldd       2,s
                    subd      #1
                    lbsr      lineat
                    leax      ,y
                    puls      y
                    lbsr      compare
                    beq       main5
                    ldd       ,s
main4               lbsr      lineat
                    leax      ,y
                    lbsr      puts
                    lbsr      putnl
main5               puls      x
                    leax      1,x
                    bra       main3
main9               ldb       <status
                    rts
main.full           ldb       #E$MemFul
                    ldx       #0
                    lbsr      perr
main.e              ldb       #EXIT_FAIL
                    rts

readf               pshs      x,y
                    lbsr      openin
                    bcc       rf1
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
                    andcc     #^Carry
                    puls      x,y,pc
rf1                 ldd       <nlines
                    cmpd      #MAXL
                    bhs       rf.full
                    ldx       <next
                    leay      LINESZ,x
                    pshs      y
                    leay      text+TEXTSZ,u
                    cmpy      ,s++
                    blo       rf.full
                    ldd       #LINESZ
                    lbsr      getline
                    bcs       rf9
                    ldd       <nlines
                    aslb
                    rola
                    leay      lines,u
                    leay      d,y
                    stx       ,y
                    lbsr      strlen
                    leax      d,x
                    leax      1,x
                    stx       <next
                    ldd       <nlines
                    addd      #1
                    std       <nlines
                    bra       rf1
rf9                 lbsr      closein
                    andcc     #^Carry
                    puls      x,y,pc
rf.full             lbsr      closein
                    orcc      #Carry
                    puls      x,y,pc

lineat              aslb
                    rola
                    leay      lines,u
                    ldy       d,y
                    rts

shell               ldd       #1
sh1                 std       <gap
                    aslb
                    rola
                    addd      <gap
                    addd      #1
                    cmpd      <nlines
                    blo       sh1
sh2                 ldd       <gap
                    std       <i
sh3                 ldd       <i
                    cmpd      <nlines
                    bhs       sh8
                    std       <j
sh4                 ldd       <j
                    cmpd      <gap
                    blo       sh7
                    subd      <gap
                    pshs      d
                    bsr       lineat
                    leax      ,y
                    ldd       <j
                    bsr       lineat
                    lbsr      compare
                    puls      d
                    bls       sh7
                    pshs      d
                    aslb
                    rola
                    leax      lines,u
                    leax      d,x
                    ldd       <j
                    aslb
                    rola
                    leay      lines,u
                    leay      d,y
                    ldd       ,x
                    pshs      d
                    ldd       ,y
                    std       ,x
                    puls      d
                    std       ,y
                    puls      d
                    std       <j
                    bra       sh4
sh7                 ldd       <i
                    addd      #1
                    std       <i
                    bra       sh3
sh8                 ldd       <gap
                    subd      #1
                    beq       sh9
                    ldx       #0
sh8a                cmpd      #3
                    blo       sh8b
                    subd      #3
                    leax      1,x
                    bra       sh8a
sh8b                tfr       x,d
                    std       <gap
                    bra       sh2
sh9                 rts

compare             pshs      x,y
                    tst       <o.r
                    beq       cp1
                    exg       x,y
cp1                 tst       <o.n
                    beq       cp3
                    bsr       num
                    pshs      d
                    exg       x,y
                    bsr       num
                    exg       x,y
                    std       ,--s
                    ldd       2,s
                    cmpd      ,s
                    leas      4,s
                    beq       cp3
                    blt       cp.lo
                    bra       cp.hi
cp3                 pshs      x,y
cp3a                lda       ,x+
                    ldb       ,y+
                    tst       <o.f
                    beq       cp4
                    lbsr      upa
                    lbsr      upb
cp4                 pshs      b
                    cmpa      ,s+
                    bne       cp8
                    tsta
                    bne       cp3a
                    puls      x,y
                    tst       <o.f
                    beq       cp9
cp5                 lda       ,x+
                    cmpa      ,y+
                    bne       cp9
                    tsta
                    bne       cp5
                    bra       cp9
cp8                 leas      4,s
cp9                 puls      x,y,pc
cp.lo               lda       #0
                    cmpa      #1
                    puls      x,y,pc
cp.hi               lda       #1
                    cmpa      #0
                    puls      x,y,pc

num                 pshs      x
nm1                 lda       ,x
                    cmpa      #C$SPAC
                    beq       nm2
                    cmpa      #9
                    bne       nm3
nm2                 leax      1,x
                    bra       nm1
nm3                 cmpa      #'-
                    bne       nm4
                    leax      1,x
                    lbsr      atou
                    bcs       nm0
                    pshs      d
                    ldd       #0
                    subd      ,s++
                    puls      x,pc
nm4                 lbsr      atou
                    bcc       nm9
nm0                 ldd       #0
nm9                 puls      x,pc

upa                 cmpa      #'a
                    blo       upa9
                    cmpa      #'z
                    bhi       upa9
                    suba      #$20
upa9                rts
upb                 cmpb      #'a
                    blo       upb9
                    cmpb      #'z
                    bhi       upb9
                    subb      #$20
upb9                rts

                    emod
eom                 equ       *
                    end
