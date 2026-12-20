* rmdir: remove empty directories

                    use       unixtools.inc

edition             set       1

ARGMAX              set       64

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/errvar.asm
                    use       lib/dirvar.asm
status              rmb       1
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
dent                rmb       DE.SZ
                    rmb       150
size                equ       .

name                fcs       /rmdir/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/err.asm
                    use       lib/path.asm
                    use       lib/opt.asm
                    use       lib/dir.asm
                    use       lib/rmd.asm

opttab              fcb       0

main                leay      opttab,pcr
                    lbsr      options
                    bcs       main.e
                    leay      ,x
                    tst       <argc
                    beq       main.e
main1               ldx       ,y++
                    beq       main9
                    pshs      x,y
                    leay      pathbuf,u
                    lbsr      fixpath
                    lbsr      rmdir1
                    puls      x,y
                    bcc       main1
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
                    bra       main1
main9               ldb       <status
                    rts
main.e              ldb       #EXIT_FAIL
                    rts

                    emod
eom                 equ       *
                    end
