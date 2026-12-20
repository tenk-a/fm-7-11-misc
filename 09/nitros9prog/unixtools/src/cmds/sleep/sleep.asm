* sleep: wait seconds

                    use       unixtools.inc

edition             set       1

ARGMAX              set       8

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
secs                rmb       2
last                rmb       1
now                 rmb       6
                    use       lib/bufs.asm
                    rmb       100
size                equ       .

name                fcs       /sleep/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/err.asm
                    use       lib/str.asm

main                leay      argv,u
                    tst       <argc
                    beq       main.e
main1               ldx       ,y++
                    beq       main2
                    pshs      x
                    lbsr      atou
                    puls      x
                    bcs       main.bad
                    addd      <secs
                    std       <secs
                    bra       main1
main2               bsr       sec
                    sta       <last
main3               ldd       <secs
                    beq       main9
main4               ldx       #10
                    os9       F$Sleep
                    bsr       sec
                    cmpa      <last
                    beq       main4
                    sta       <last
                    ldd       <secs
                    subd      #1
                    std       <secs
                    bra       main3
main9               clrb
                    rts
main.bad            ldb       #E$IllArg
                    lbsr      perr
main.e              ldb       #EXIT_FAIL
                    rts

sec                 leax      now,u
                    os9       F$Time
                    lda       5,x
                    rts

                    emod
eom                 equ       *
                    end
