* rm: remove files

                    use       unixtools.inc

edition             set       1

ARGMAX              set       64

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
                    use       lib/dirvar.asm
o.f                 rmb       1
o.r                 rmb       1
o.uR                rmb       1
status              rmb       1
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
wpath               rmb       PATHMAX
dent                rmb       DE.SZ
                    rmb       300
size                equ       .

name                fcs       /rm/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/path.asm
                    use       lib/opt.asm
                    use       lib/dir.asm
                    use       lib/rmd.asm

opttab              fcb       'f,o.f
                    fcb       'r,o.r
                    fcb       'R,o.uR
                    fcb       0

main                leay      opttab,pcr
                    lbsr      options
                    bcs       main.e
                    leay      ,x
                    lda       <o.uR
                    ora       <o.r
                    sta       <o.r
                    tst       <argc
                    bne       main1
                    tst       <o.f
                    beq       main.e
main1               ldx       ,y++
                    beq       main9
                    pshs      y
                    leay      pathbuf,u
                    lbsr      fixpath
                    leay      wpath,u
main2               lda       ,x+
                    sta       ,y+
                    bne       main2
                    leax      wpath,u
                    bsr       rmpath
                    puls      y
                    bra       main1
main9               ldb       <status
                    rts
main.e              ldb       #EXIT_FAIL
                    rts

rmpath              pshs      x
                    lda       #DIR.+READ.
                    os9       I$Open
                    ldx       ,s
                    bcc       rmp.dir
                    os9       I$Delete
                    bcc       rmp9
                    tst       <o.f
                    beq       rmp.err
                    cmpb      #E$PNNF
                    beq       rmp9
rmp.err             lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
rmp9                puls      x,pc
rmp.dir             tst       <o.r
                    bne       rmp1
                    os9       I$Close
                    ldb       #E$FNA
                    bra       rmp.err
rmp1                pshs      a
                    lbsr      strlen
                    leay      d,x
rmp2                lda       ,s
                    leax      dent,u
                    lbsr      readdir
                    bcs       rmp5
                    lda       ,x
                    cmpa      #'.
                    bne       rmp3
                    lda       1,x
                    beq       rmp2
                    cmpa      #'.
                    bne       rmp3
                    tst       2,x
                    beq       rmp2
rmp3                lbsr      strlen
                    pshs      y
                    addd      ,s
                    pshs      d
                    leay      wpath+PATHMAX-2,u
                    cmpy      ,s++
                    puls      y
                    blo       rmp.long
                    lda       #'/
                    sta       ,y
                    pshs      y
                    leay      1,y
rmp4                lda       ,x+
                    sta       ,y+
                    bne       rmp4
                    leax      wpath,u
                    bsr       rmpath
                    puls      y
                    clr       ,y
                    bra       rmp2
rmp.long            ldb       #E$BPNam
                    bra       rmp6
rmp5                cmpb      #E$EOF
                    beq       rmp7
rmp6                leax      wpath,u
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
rmp7                puls      a
                    os9       I$Close
                    ldx       ,s
                    lbsr      rmdir1
                    bcc       rmp9
                    lbra      rmp.err

                    emod
eom                 equ       *
                    end
