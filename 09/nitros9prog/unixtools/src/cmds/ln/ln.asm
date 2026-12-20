* ln: make hard links

                    use       unixtools.inc

edition             set       1

ARGMAX              set       4

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/errvar.asm
                    use       lib/dirvar.asm
                    use       lib/linkvar.asm
o.f                 rmb       1
o.s                 rmb       1
slsn                rmb       3
sbase               rmb       2
dbase               rmb       2
dpa                 rmb       1
dpar                rmb       2
opnds               rmb       2
attr                rmb       1
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
spath               rmb       PATHMAX
dpath               rmb       PATHMAX
dfull               rmb       PATHMAX
dev1                rmb       32
dev2                rmb       32
                    rmb       250
size                equ       .

name                fcs       /ln/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/err.asm
                    use       lib/path.asm
                    use       lib/opt.asm
                    use       lib/dir.asm
                    use       lib/getfdi.asm
                    use       lib/link.asm
                    use       lib/pathx.asm

opttab              fcb       'f,o.f
                    fcb       's,o.s
                    fcb       0
dot                 fcn       "."

main                leay      opttab,pcr
                    lbsr      options
                    bcs       main.e
                    leay      ,x
                    sty       <opnds
                    ldb       #E$UnkSvc
                    tst       <o.s
                    lbne      err0
                    lda       <argc
                    beq       main.e
                    cmpa      #2
                    bhi       main.e
                    ldx       ,y
                    leay      spath,u
                    lbsr      fixcopy
                    lbsr      splitp
                    lbcs      err.s
                    sty       <sbase
                    lda       #DIR.+READ.
                    lbsr      opendir
                    lbcs      err.s
                    ldx       <sbase
                    lbsr      dscan
                    bcs       main.cs
                    leax      dev1,u
                    lbsr      devname
                    bcs       main.cs
                    leax      attr,u
                    pshs      y
                    leay      dlsn,u
                    ldb       #1
                    lbsr      getfdi
                    puls      y
                    bcs       main.cs
                    ldb       #E$FNA
                    tst       <attr
                    bmi       main.cs
                    os9       I$Close
                    ldd       <dlsn
                    std       <slsn
                    lda       <dlsn+2
                    sta       <slsn+2
                    ldy       <opnds
                    ldx       2,y
                    bne       main1
                    leax      dot,pcr
main1               leay      dpath,u
                    lbsr      fixcopy
                    leax      dpath,u
                    stx       <dpar
                    lda       #DIR.+UPDAT.
                    pshs      x
                    os9       I$Open
                    puls      x
                    bcs       main2
                    sta       <dpa
                    ldy       <sbase
                    sty       <dbase
                    leax      dpath,u
                    leay      dfull,u
                    tfr       y,d
                    ldy       <dbase
                    lbsr      joinp
                    bra       main3
main2               leay      dfull,u
                    lbsr      strcpy
                    lbsr      splitp
                    lbcs      err.d
                    sty       <dbase
                    stx       <dpar
                    lda       #DIR.+UPDAT.
                    lbsr      opendir
                    lbcs      err.d
                    sta       <dpa
main3               ldx       <dbase
                    lbsr      okname
                    bcs       main.cd
                    lda       <dpa
                    leax      dev2,u
                    lbsr      devname
                    bcs       main.cd
                    leax      dev1,u
                    leay      dev2,u
                    lbsr      samedev
                    bcs       main.cd
                    lda       <dpa
                    ldx       <dbase
                    lbsr      dscan
                    bcs       main5
                    ldb       #E$CEF
                    tst       <o.f
                    beq       main.cd
                    ldx       <dlsn
                    cmpx      <slsn
                    bne       main4
                    lda       <dlsn+2
                    cmpa      <slsn+2
                    beq       main.cd
main4               leax      dfull,u
                    os9       I$Delete
                    bcs       main.cd
                    lda       <dpa
                    os9       I$Close
                    ldx       <dpar
                    lda       #DIR.+UPDAT.
                    lbsr      opendir
                    bcs       err.d
                    sta       <dpa
                    ldx       <dbase
                    lbsr      dscan
main5               ldd       <slsn
                    std       <dlsn
                    lda       <slsn+2
                    sta       <dlsn+2
                    lda       <dpa
                    lbsr      lnkinc
                    bcs       main.cd
                    ldx       <dbase
                    lbsr      dput
                    bcs       main.cd
                    os9       I$Close
                    clrb
                    rts
main.e              ldb       #EXIT_FAIL
                    rts
main.cs             pshs      b
                    os9       I$Close
                    puls      b
err.s               ldx       [opnds,u]
                    bra       err1
main.cd             pshs      b
                    lda       <dpa
                    os9       I$Close
                    puls      b
err.d               ldx       <opnds
                    ldx       2,x
                    bne       err1
err0                ldx       #0
err1                lbsr      perr
                    ldb       #EXIT_FAIL
                    rts

                    emod
eom                 equ       *
                    end
