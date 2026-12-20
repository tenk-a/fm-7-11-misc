* uniq: the lines, without the repeated ones next to each other

                    use       unixtools.inc

edition             set       1

ARGMAX              set       8
INSZ                set       255
LINESZ              set       256

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/invar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
o.c                 rmb       1
o.d                 rmb       1
o.u                 rmb       1
have                rmb       1
times               rmb       2
cur                 rmb       2
prev                rmb       2
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
line1               rmb       LINESZ
line2               rmb       LINESZ
                    rmb       150
size                equ       .

name                fcs       /uniq/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/in.asm
                    use       lib/inopen.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/path.asm
                    use       lib/opt.asm

opttab              fcb       'c,o.c
                    fcb       'd,o.d
                    fcb       'u,o.u
                    fcb       0
dash                fcn       "-"

main                leay      opttab,pcr
                    lbsr      options
                    bcs       main.e
                    ldx       ,x
                    bne       main1
                    leax      dash,pcr
main1               lbsr      openin
                    bcc       main2
                    lbsr      perr
main.e              ldb       #EXIT_FAIL
                    rts
main2               leax      line1,u
                    stx       <cur
                    leax      line2,u
                    stx       <prev
main3               ldx       <cur
                    ldd       #LINESZ
                    lbsr      getline
                    bcs       main8
                    tst       <have
                    beq       main5
                    ldy       <prev
main4               lda       ,x+
                    cmpa      ,y+
                    bne       main5
                    tsta
                    bne       main4
                    ldd       <times
                    addd      #1
                    std       <times
                    bra       main3
main5               tst       <have
                    beq       main6
                    bsr       show
main6               inc       <have
                    ldd       #1
                    std       <times
                    ldx       <cur
                    ldy       <prev
                    stx       <prev
                    sty       <cur
                    bra       main3
main8               tst       <have
                    beq       main9
                    bsr       show
main9               lbsr      closein
                    clrb
                    rts

show                ldd       <times
                    cmpd      #1
                    bne       sh1
                    tst       <o.d
                    bne       sh9
                    bra       sh2
sh1                 tst       <o.u
                    bne       sh9
sh2                 tst       <o.c
                    beq       sh3
                    lda       #7
                    sta       <putw
                    ldd       <times
                    lbsr      putu
                    lda       #C$SPAC
                    lbsr      putc
sh3                 ldx       <prev
                    lbsr      puts
                    lbsr      putnl
sh9                 rts

                    emod
eom                 equ       *
                    end
