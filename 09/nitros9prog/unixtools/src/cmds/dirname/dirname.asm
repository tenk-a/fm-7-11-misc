* dirname: a path without its last name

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

name                fcs       /dirname/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/str.asm

dot                 fcn       "."
slash               fcn       "/"

main                lda       <argc
                    cmpa      #1
                    bne       main.e
                    ldx       argv,u
                    bsr       cutsl
                    leay      ,x
                    ldd       #0
                    pshs      d
dn1                 lda       ,y+
                    beq       dn2
                    cmpa      #'/
                    bne       dn1
                    leay      -1,y
                    sty       ,s
                    leay      1,y
                    bra       dn1
dn2                 puls      y
                    cmpy      #0
                    bne       dn3
                    leax      dot,pcr
                    bra       dn9
dn3                 clr       ,y
                    bsr       cutsl
                    tst       ,x
                    bne       dn9
                    leax      slash,pcr
dn9                 lbsr      puts
                    lbsr      putnl
                    clrb
                    rts
main.e              ldb       #EXIT_FAIL
                    rts

cutsl               pshs      x
                    lbsr      strlen
                    leay      d,x
cs1                 ldd       ,s
                    addd      #1
                    pshs      d
                    cmpy      ,s++
                    bls       cs9
                    lda       -1,y
                    cmpa      #'/
                    bne       cs9
                    clr       ,-y
                    bra       cs1
cs9                 puls      x,pc

                    emod
eom                 equ       *
                    end
