* cat: concatenate files to the standard output

                    use       unixtools.inc

edition             set       1

INSZ                set       255

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/invar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
o.b                 rmb       1
o.n                 rmb       1
o.s                 rmb       1
o.uE                rmb       1
o.u                 rmb       1
anyopt              rmb       1
status              rmb       1
atbol               rmb       1
blank               rmb       1
lineno              rmb       2
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
                    rmb       200
size                equ       .

name                fcs       /cat/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/outblk.asm
                    use       lib/in.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/path.asm
                    use       lib/opt.asm

opttab              fcb       'b,o.b
                    fcb       'n,o.n
                    fcb       's,o.s
                    fcb       'E,o.uE
                    fcb       'u,o.u
                    fcb       0
dash                fcn       "-"

main                leay      opttab,pcr
                    lbsr      options
                    bcc       main1
                    ldb       #EXIT_FAIL
                    rts
main1               leay      ,x
                    lda       <o.b
                    beq       main2
                    clr       <o.n
main2               ora       <o.n
                    ora       <o.s
                    ora       <o.uE
                    sta       <anyopt
                    lda       #1
                    sta       <atbol
                    tst       <argc
                    bne       main4
                    leax      dash,pcr
                    bsr       catname
                    bra       main9
main4               ldx       ,y++
                    beq       main9
                    bsr       catname
                    bra       main4
main9               ldb       <status
                    rts

catname             pshs      y
                    lda       ,x
                    cmpa      #'-
                    bne       catn1
                    tst       1,x
                    bne       catn1
                    clr       <inpath
                    bsr       catpath
                    bra       catn9
catn1               pshs      x
                    leay      pathbuf,u
                    lbsr      fixpath
                    lda       #READ.
                    os9       I$Open
                    puls      x
                    bcs       catn.err
                    sta       <inpath
                    bsr       catpath
                    lda       <inpath
                    os9       I$Close
                    bra       catn9
catn.err            lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
catn9               puls      y,pc

catpath             lbsr      inreset
                    tst       <anyopt
                    bne       catp2
                    pshs      x
catp1               lbsr      fill
                    bcs       catp.end
                    lbsr      putblk
                    bra       catp1
catp.end            puls      x
                    bra       catp.eof
catp2               lbsr      getct
                    bcs       catp.eof
                    tst       <atbol
                    beq       catp5
                    cmpa      #NL
                    bne       catp4
                    tst       <o.s
                    beq       catp3
                    tst       <blank
                    bne       catp2
catp3               sta       <blank
                    tst       <o.n
                    beq       catp5
                    bsr       number
                    bra       catp5
catp4               clr       <blank
                    ldb       <o.n
                    orb       <o.b
                    beq       catp5
                    bsr       number
catp5               clr       <atbol
                    cmpa      #NL
                    bne       catp6
                    sta       <atbol
                    tst       <o.uE
                    beq       catp6
                    pshs      a
                    lda       #'$
                    lbsr      putc
                    puls      a
catp6               lbsr      putc
                    bra       catp2
catp.eof            cmpb      #E$EOF
                    beq       catp9
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
catp9               rts

number              pshs      d
                    ldd       <lineno
                    addd      #1
                    std       <lineno
                    lda       #6
                    sta       <putw
                    ldd       <lineno
                    lbsr      putu
                    lda       #9
                    lbsr      putc
                    puls      d,pc

                    emod
eom                 equ       *
                    end
