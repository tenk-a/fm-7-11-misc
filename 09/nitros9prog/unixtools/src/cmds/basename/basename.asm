* basename: the last name of a path

                    use       unixtools.inc

edition             set       1

ARGMAX              set       4

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/strvar.asm
                    use       lib/bufs.asm
                    rmb       100
size                equ       .

name                fcs       /basename/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/str.asm

main                lda       <argc
                    beq       main.e
                    cmpa      #2
                    bhi       main.e
                    ldx       argv,u
                    lbsr      strlen
                    leay      d,x
bn1                 pshs      x
                    cmpy      ,s
                    puls      x
                    bls       bn2
                    lda       -1,y
                    cmpa      #'/
                    bne       bn2
                    clr       ,-y
                    bra       bn1
bn2                 tst       ,x
                    bne       bn3
                    lda       #'/
                    sta       ,x
                    clr       1,x
                    bra       bn9
bn3                 leay      ,x
bn4                 lda       ,y+
                    beq       bn5
                    cmpa      #'/
                    bne       bn4
                    leax      ,y
                    bra       bn4
bn5                 ldy       argv+2,u
                    beq       bn9
                    pshs      x
                    lbsr      strlen
                    pshs      d
                    leax      ,y
                    lbsr      strlen
                    cmpd      ,s
                    bhs       bn8
                    ldx       2,s
                    ldd       ,s
                    leax      d,x
                    pshs      x
                    leax      ,y
                    lbsr      strlen
                    negb
                    ldx       ,s
                    leax      b,x
                    stx       ,s
bn6                 lda       ,x+
                    cmpa      ,y+
                    bne       bn7
                    tsta
                    bne       bn6
                    clr       [,s]
bn7                 leas      2,s
bn8                 leas      2,s
                    puls      x
bn9                 lbsr      puts
                    lbsr      putnl
                    clrb
                    rts
main.e              ldb       #EXIT_FAIL
                    rts

                    emod
eom                 equ       *
                    end
