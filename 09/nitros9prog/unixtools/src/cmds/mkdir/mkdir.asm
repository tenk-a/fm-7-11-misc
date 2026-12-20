* mkdir: make directories

                    use       unixtools.inc

edition             set       1

ARGMAX              set       64

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/errvar.asm
o.p                 rmb       1
status              rmb       1
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
                    rmb       150
size                equ       .

name                fcs       /mkdir/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/err.asm
                    use       lib/path.asm
                    use       lib/opt.asm

opttab              fcb       'p,o.p
                    fcb       0

DIRATT              equ       READ.+WRITE.+EXEC.+PREAD.+PEXEC.

main                leay      opttab,pcr
                    lbsr      options
                    bcs       main.e
                    leay      ,x
                    tst       <argc
                    beq       main.e
main1               ldx       ,y++
                    beq       main9
                    bsr       mkone
                    bra       main1
main9               ldb       <status
                    rts
main.e              ldb       #EXIT_FAIL
                    rts

mkone               pshs      x,y
                    leay      pathbuf,u
                    lbsr      fixpath
                    tst       <o.p
                    beq       mk5
                    leay      ,x
                    lda       ,y
                    cmpa      #'/
                    bne       mk2
                    leay      1,y
mk1                 lda       ,y+
                    beq       mk5
                    cmpa      #'/
                    bne       mk1
mk2                 lda       ,y+
                    beq       mk5
                    cmpa      #'/
                    bne       mk2
                    clr       -1,y
                    bsr       mkdir
                    lda       #'/
                    sta       -1,y
                    bra       mk2
mk5                 bsr       mkdir
                    bcc       mk9
                    cmpb      #E$CEF
                    bne       mk.err
                    tst       <o.p
                    bne       mk9
mk.err              ldx       ,s
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
mk9                 puls      x,y,pc

mkdir               pshs      x
                    lda       #UPDAT.
                    ldb       #DIRATT
                    os9       I$MakDir
                    puls      x,pc

                    emod
eom                 equ       *
                    end
