* tr: translate or delete characters (standard input to output)

                    use       unixtools.inc

edition             set       1

ARGMAX              set       8
INSZ                set       255

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/invar.asm
                    use       lib/errvar.asm
o.d                 rmb       1
o.s                 rmb       1
n1                  rmb       2
n2                  rmb       2
last                rmb       2
setend              rmb       2
                    use       lib/bufs.asm
set1                rmb       256
set2                rmb       256
map                 rmb       256
del                 rmb       256
sq                  rmb       256
                    rmb       150
size                equ       .

name                fcs       /tr/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/in.asm
                    use       lib/opt.asm
                    use       lib/err.asm

opttab              fcb       'd,o.d
                    fcb       's,o.s
                    fcb       0

main                leay      opttab,pcr
                    lbsr      options
                    lbcs      main.e
                    leay      ,x
                    ldx       ,y
                    lbeq      main.e
                    pshs      y
                    leay      set1,u
                    lbsr      expand
                    std       <n1
                    puls      y
                    ldx       2,y
                    beq       main1
                    leay      set2,u
                    lbsr      expand
                    std       <n2
                    bra       main2
main1               tst       <o.d
                    bne       main2
                    tst       <o.s
                    lbeq      main.e
main2               leax      map,u
                    clrb
main3               stb       ,x+
                    incb
                    bne       main3
                    tst       <o.d
                    bne       main6
                    ldd       <n2
                    beq       main8
                    ldx       #0
main4               cmpx      <n1
                    bhs       main8
                    tfr       x,d
                    cmpd      <n2
                    blo       main5
                    ldd       <n2
                    subd      #1
main5               leay      set2,u
                    lda       d,y
                    pshs      a
                    leay      set1,u
                    tfr       x,d
                    ldb       d,y
                    clra
                    leay      map,u
                    leay      d,y
                    puls      a
                    sta       ,y
                    leax      1,x
                    bra       main4
main6               leax      set1,u
                    leay      del,u
                    ldd       <n1
                    bsr       mark
main8               tst       <o.s
                    beq       main10
                    ldd       <n2
                    beq       main9
                    leax      set2,u
                    bra       main9a
main9               leax      set1,u
                    ldd       <n1
main9a              leay      sq,u
                    bsr       mark
main10              ldd       #-1
                    std       <last
main11              lbsr      getc
                    bcs       main99
                    tfr       a,b
                    clra
                    leay      del,u
                    tst       d,y
                    bne       main11
                    leay      map,u
                    ldb       d,y
                    clra
                    cmpd      <last
                    bne       main12
                    leay      sq,u
                    tst       d,y
                    bne       main11
main12              std       <last
                    tfr       b,a
                    lbsr      putc
                    bra       main11
main99              clrb
                    rts
main.e              ldb       #EXIT_FAIL
                    rts

mark                pshs      d,y
mk1                 ldd       ,s
                    beq       mk9
                    subd      #1
                    std       ,s
                    ldb       ,x+
                    clra
                    ldy       2,s
                    leay      d,y
                    lda       #1
                    sta       ,y
                    bra       mk1
mk9                 puls      d,y,pc

expand              pshs      y
                    leay      256,y
                    sty       <setend
                    ldy       ,s
ex1                 lda       ,x
                    beq       ex9
                    bsr       onech
                    ldb       ,x
                    cmpb      #'-
                    bne       ex4
                    ldb       1,x
                    beq       ex4
                    leax      1,x
                    pshs      a
                    bsr       onech
                    tfr       a,b
                    puls      a
ex2                 pshs      b
                    cmpa      ,s+
                    bhi       ex1
                    bsr       put1
                    inca
                    bne       ex2
                    bra       ex1
ex4                 bsr       put1
                    bra       ex1
ex9                 tfr       y,d
                    subd      ,s++
                    rts
put1                cmpy      <setend
                    bhs       put19
                    sta       ,y+
put19               rts
onech               lda       ,x+
                    cmpa      #'\
                    bne       oc9
                    lda       ,x+
                    cmpa      #'n
                    bne       oc1
                    lda       #NL
                    rts
oc1                 cmpa      #'t
                    bne       oc2
                    lda       #9
                    rts
oc2                 cmpa      #'r
                    bne       oc3
                    lda       #C$CR
                    rts
oc3                 cmpa      #'0
                    blo       oc8
                    cmpa      #'7
                    bhi       oc8
                    suba      #'0
                    pshs      a
                    ldb       #2
oc4                 lda       ,x
                    suba      #'0
                    blo       oc5
                    cmpa      #7
                    bhi       oc5
                    leax      1,x
                    pshs      a
                    lda       1,s
                    asla
                    asla
                    asla
                    adda      ,s+
                    sta       ,s
                    decb
                    bne       oc4
oc5                 puls      a,pc
oc8                 tsta
                    bne       oc9
                    leax      -1,x
                    lda       #'\
oc9                 rts

                    emod
eom                 equ       *
                    end
