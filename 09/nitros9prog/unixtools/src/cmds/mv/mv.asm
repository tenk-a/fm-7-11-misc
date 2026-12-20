* mv: move (rename) files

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
                    use       lib/linkvar.asm
o.f                 rmb       1
o.n                 rmb       1
status              rmb       1
todir               rmb       1
sdir                rmb       1
slsn                rmb       3
spos                rmb       2
spdot               rmb       3
dpdot               rmb       3
sbase               rmb       2
spar                rmb       2
dbase               rmb       2
dpar                rmb       2
dpa                 rmb       1
spa                 rmb       1
srcarg              rmb       2
attr                rmb       1
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
spath               rmb       PATHMAX
dpath               rmb       PATHMAX
dpcopy              rmb       PATHMAX
dfull               rmb       PATHMAX
nbuf                rmb       PATHMAX
dev1                rmb       32
dev2                rmb       32
                    rmb       250
size                equ       .

name                fcs       /mv/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/path.asm
                    use       lib/opt.asm
                    use       lib/dir.asm
                    use       lib/getfdi.asm
                    use       lib/link.asm
                    use       lib/pathx.asm

opttab              fcb       'f,o.f
                    fcb       'n,o.n
                    fcb       0
nullnm              fcb       0

main                leay      opttab,pcr
                    lbsr      options
                    bcs       main.e
                    lda       <argc
                    cmpa      #2
                    blo       main.e
                    deca
                    asla
                    ldy       a,x
                    pshs      x
                    leax      ,y
                    leay      dpath,u
                    lbsr      fixcopy
                    lda       #DIR.+READ.
                    lbsr      opendir
                    bcs       main1
                    os9       I$Close
                    inc       <todir
main1               puls      y
                    lda       <argc
                    cmpa      #2
                    beq       main2
                    tst       <todir
                    bne       main2
                    ldb       #E$BPNam
                    leax      dpath,u
                    lbsr      perr
main.e              ldb       #EXIT_FAIL
                    rts
main2               ldx       ,y++
                    ldd       ,y
                    beq       main9
                    stx       <srcarg
                    pshs      y
                    bsr       move
                    puls      y
                    bcc       main2
                    ldx       <srcarg
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
                    bra       main2
main9               ldb       <status
                    rts

move                leay      spath,u
                    lbsr      fixcopy
                    lbsr      splitp
                    bcs       mv.r
                    stx       <spar
                    sty       <sbase
                    lda       ,y
                    cmpa      #'.
                    bne       mv1
                    lda       1,y
                    beq       mv.bad
                    cmpa      #'.
                    bne       mv1
                    tst       2,y
                    bne       mv1
mv.bad              ldb       #E$BPNam
mv.r                rts
mv1                 lda       #DIR.+READ.
                    lbsr      opendir
                    bcs       mv.r
                    sta       <spa
                    ldx       <sbase
                    lbsr      dscan
                    bcs       mv.cs
                    ldd       <dlsn
                    std       <slsn
                    lda       <dlsn+2
                    sta       <slsn+2
                    ldd       <dpos
                    std       <spos
                    ldd       <ddot
                    std       <spdot
                    lda       <ddot+2
                    sta       <spdot+2
                    lda       <spa
                    leax      dev1,u
                    lbsr      devname
                    bcs       mv.cs
                    leax      attr,u
                    leay      slsn,u
                    ldb       #1
                    lbsr      getfdi
                    bcs       mv.cs
                    clr       <sdir
                    tst       <attr
                    bpl       mv2
                    inc       <sdir
mv2                 lda       <spa
                    os9       I$Close
                    tst       <todir
                    beq       mv3
                    leax      dpath,u
                    stx       <dpar
                    ldy       <sbase
                    sty       <dbase
                    leay      dfull,u
                    tfr       y,d
                    ldy       <dbase
                    lbsr      joinp
                    bra       mv4
mv3                 leax      dpath,u
                    leay      dfull,u
                    lbsr      strcpy
                    leay      dpcopy,u
                    lbsr      strcpy
                    leax      ,y
                    lbsr      splitp
                    bcs       mv.r2
                    stx       <dpar
                    sty       <dbase
mv4                 ldx       <dbase
                    lbsr      okname
                    bcs       mv.r2
                    lbsr      opendp
                    bcs       mv.r2
                    leax      dev2,u
                    lbsr      devname
                    bcs       mv.cd
                    leax      dev1,u
                    leay      dev2,u
                    lbsr      samedev
                    bcs       mv.cd
                    lbsr      dscandp
                    bcs       mv6
                    ldx       <dlsn
                    cmpx      <slsn
                    bne       mv5
                    lda       <dlsn+2
                    cmpa      <slsn+2
                    lbeq      mv.done
mv5                 tst       <o.n
                    lbne      mv.done
                    lda       <dpa
                    leax      attr,u
                    leay      dlsn,u
                    ldb       #1
                    lbsr      getfdi
                    bcs       mv.cd
                    ldb       #E$CEF
                    tst       <attr
                    bmi       mv.cd
                    tst       <sdir
                    bne       mv.cd
                    lda       <dpa
                    os9       I$Close
                    leax      dfull,u
                    os9       I$Delete
                    bcs       mv.r2
                    bsr       opendp
                    bcs       mv.r2
                    bsr       dscandp
mv6                 ldd       <ddot
                    std       <dpdot
                    lda       <ddot+2
                    sta       <dpdot+2
                    tst       <sdir
                    beq       mv7
                    ldd       <dfree
                    pshs      d
                    lbsr      notin
                    puls      x
                    stx       <dfree
                    bcs       mv.cd
mv7                 ldd       <slsn
                    std       <dlsn
                    lda       <slsn+2
                    sta       <dlsn+2
                    lda       <dpa
                    ldx       <dbase
                    lbsr      dput
                    bcs       mv.cd
                    os9       I$Close
                    ldx       <spar
                    lda       #DIR.+UPDAT.
                    lbsr      opendir
                    bcs       mv.r2
                    sta       <spa
                    ldd       <spos
                    std       <dpos
                    lda       <spa
                    lbsr      dclr
                    pshs      cc,b
                    os9       I$Close
                    puls      cc,b
                    bcs       mv.r2
                    tst       <sdir
                    beq       mv.ok
                    ldd       <spdot
                    cmpd      <dpdot
                    bne       mv8
                    lda       <spdot+2
                    cmpa      <dpdot+2
                    beq       mv.ok
mv8                 leax      dfull,u
                    lda       #DIR.+UPDAT.
                    lbsr      opendir
                    bcs       mv.r2
                    leay      dpdot,u
                    lbsr      dsetdd
                    pshs      cc,b
                    os9       I$Close
                    puls      cc,b
                    bcs       mv.r2
mv.ok               andcc     #^Carry
                    rts
mv.done             lda       <dpa
                    os9       I$Close
                    bra       mv.ok
mv.cs               pshs      b
                    lda       <spa
                    os9       I$Close
                    puls      b
                    orcc      #Carry
                    rts
mv.cd               pshs      b
                    lda       <dpa
                    os9       I$Close
                    puls      b
mv.r2               orcc      #Carry
                    rts

opendp              ldx       <dpar
                    lda       #DIR.+UPDAT.
                    lbsr      opendir
                    bcs       odp9
                    sta       <dpa
odp9                rts

dscandp             lda       <dpa
                    ldx       <dbase
                    lbra      dscan

notin               ldx       <dpar
                    leay      nbuf,u
                    lbsr      strcpy
                    leax      ,y
nti1                lda       #DIR.+READ.
                    lbsr      opendir
                    bcs       nti9
                    pshs      x
                    leax      nullnm,pcr
                    lbsr      dscan
                    os9       I$Close
                    puls      x
                    ldd       <ddot
                    cmpd      <slsn
                    bne       nti2
                    lda       <ddot+2
                    cmpa      <slsn+2
                    beq       nti.in
nti2                ldd       <ddot
                    cmpd      <ddotdot
                    bne       nti3
                    lda       <ddot+2
                    cmpa      <ddotdot+2
                    beq       nti.ok
nti3                lbsr      strlen
                    cmpd      #PATHMAX-4
                    bhs       nti.in
                    leay      d,x
                    ldd       #"/.
                    std       ,y++
                    ldd       #'.*256
                    std       ,y
                    bra       nti1
nti.in              ldb       #E$BPNam
                    orcc      #Carry
nti9                rts
nti.ok              andcc     #^Carry
                    rts

                    emod
eom                 equ       *
                    end
