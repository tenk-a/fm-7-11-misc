* cp: copy files

                    use       unixtools.inc

edition             set       1

ARGMAX              set       64
CPSZ                set       2048
FDN                 set       FD.SEG+FDSL.S

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
                    use       lib/dirvar.asm
o.f                 rmb       1
o.n                 rmb       1
o.p                 rmb       1
o.r                 rmb       1
o.uR                rmb       1
status              rmb       1
todir               rmb       1
inp                 rmb       1
outp                rmb       1
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
spath               rmb       PATHMAX
dpath               rmb       PATHMAX
dent                rmb       DE.SZ
sfd                 rmb       FDN
dfd                 rmb       FDN
cpbuf               rmb       CPSZ
                    rmb       300
size                equ       .

name                fcs       /cp/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/path.asm
                    use       lib/opt.asm
                    use       lib/dir.asm
                    use       lib/setattr.asm
                    use       lib/pathx.asm

opttab              fcb       'f,o.f
                    fcb       'n,o.n
                    fcb       'p,o.p
                    fcb       'r,o.r
                    fcb       'R,o.uR
                    fcb       0

main                leay      opttab,pcr
                    lbsr      options
                    lbcs      main.e
                    lda       <o.uR
                    ora       <o.r
                    sta       <o.r
                    lda       <argc
                    cmpa      #2
                    lblo      main.e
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
                    bra       main.e
main2               ldx       ,y++
                    ldd       ,y
                    beq       main9
                    pshs      y
                    leay      spath,u
                    lbsr      fixcopy
                    tst       <todir
                    beq       main3
                    lbsr      addbase
main3               leax      spath,u
                    leay      dpath,u
                    lbsr      copy
                    tst       <todir
                    beq       main4
                    leax      dpath,u
                    lbsr      cutlast
main4               puls      y
                    bra       main2
main9               ldb       <status
                    rts
main.e              ldb       #EXIT_FAIL
                    rts

copy                leax      spath,u
                    lda       #DIR.+READ.
                    lbsr      opendir
                    lbcc      cpdir
                    lda       #READ.
                    lbsr      opendir
                    lbcs      err.s
                    sta       <inp
                    ldb       #SS.FD
                    leax      sfd,u
                    ldy       #FDN
                    os9       I$GetStt
                    lbcs      err.sc
                    leax      dpath,u
                    lda       #WRITE.
                    ldb       sfd+FD.ATT,u
                    andb      #$FF-DIR.
                    pshs      x
                    os9       I$Create
                    puls      x
                    bcc       cp5
                    cmpb      #E$CEF
                    lbne      err.dc
                    tst       <o.n
                    lbne      cp.skip
                    lda       #WRITE.
                    lbsr      opendir
                    bcc       cp3
                    tst       <o.f
                    lbeq      err.dc
                    os9       I$Delete
                    lbcs      err.dc
                    leax      dpath,u
                    lda       #WRITE.
                    ldb       sfd+FD.ATT,u
                    andb      #$FF-DIR.
                    os9       I$Create
                    lbcs      err.dc
                    bra       cp5
cp3                 sta       <outp
                    ldb       #SS.FD
                    leax      dfd,u
                    ldy       #FDN
                    os9       I$GetStt
                    lbcs      err.dcc
                    ldd       sfd+FD.SEG,u
                    bne       cp4
                    tst       sfd+FD.SEG+2,u
                    beq       cp4a
cp4                 cmpd      dfd+FD.SEG,u
                    bne       cp4a
                    lda       sfd+FD.SEG+2,u
                    cmpa      dfd+FD.SEG+2,u
                    bne       cp4a
                    ldb       #E$CEF
                    lbra      err.dcc
cp4a                lda       <outp
                    ldb       #SS.Size
                    ldx       #0
                    pshs      u
                    ldu       #0
                    os9       I$SetStt
                    puls      u
                    lbcs      err.dcc
                    lda       <outp
cp5                 sta       <outp
cp6                 lda       <inp
                    leax      cpbuf,u
                    ldy       #CPSZ
                    os9       I$Read
                    bcs       cp7
                    lda       <outp
                    os9       I$Write
                    lbcs      err.dcc
                    bra       cp6
cp7                 cmpb      #E$EOF
                    lbne      err.scc
                    tst       <o.p
                    beq       cp8
                    lda       <outp
                    ldb       #SS.FD
                    leax      sfd,u
                    ldy       #FD.Creat+3
                    os9       I$SetStt
                    lda       <outp
                    ldb       sfd+FD.ATT,u
                    lbsr      setattr
cp8                 lda       <outp
                    os9       I$Close
                    lda       <inp
                    os9       I$Close
                    rts
cp.skip             lda       <inp
                    os9       I$Close
                    rts

cpdir               sta       <inp
                    tst       <o.r
                    bne       cpd1
                    ldb       #E$FNA
                    bra       err.sc
cpd1                ldb       #SS.FD
                    leax      sfd,u
                    ldy       #FDN
                    os9       I$GetStt
                    bcs       err.sc
                    leax      dpath,u
                    lda       #UPDAT.
                    ldb       sfd+FD.ATT,u
                    os9       I$MakDir
                    bcc       cpd2
                    cmpb      #E$CEF
                    bne       err.sc.d
cpd2                lda       <inp
                    pshs      a
cpd3                lda       ,s
                    leax      dent,u
                    lbsr      readdir
                    bcs       cpd8
                    lda       ,x
                    cmpa      #'.
                    bne       cpd4
                    lda       1,x
                    beq       cpd3
                    cmpa      #'.
                    bne       cpd4
                    tst       2,x
                    beq       cpd3
cpd4                leay      ,x
                    leax      spath,u
                    lbsr      addent
                    bcs       cpd.long
                    leax      dpath,u
                    lbsr      addent
                    bcs       cpd.long1
                    lbsr      copy
                    leax      dpath,u
                    lbsr      cutlast
cpd.long1           leax      spath,u
                    lbsr      cutlast
                    bra       cpd3
cpd.long            ldb       #E$BPNam
                    leax      spath,u
                    lbsr      perr
                    bra       cpd3
cpd8                lda       ,s
                    ldb       #SS.FD
                    leax      sfd,u
                    ldy       #FDN
                    os9       I$GetStt
                    puls      a
                    bcs       err.sc.p
                    os9       I$Close
                    tst       <o.p
                    beq       cpd9
                    leax      dpath,u
                    lda       #DIR.+UPDAT.
                    lbsr      opendir
                    bcs       cpd9
                    ldb       #SS.FD
                    leax      sfd,u
                    ldy       #FD.Creat+3
                    os9       I$SetStt
                    os9       I$Close
cpd9                rts

err.sc.p            pshs      b
                    os9       I$Close
                    puls      b
                    bra       err.s

err.scc             pshs      b
                    lda       <outp
                    os9       I$Close
                    puls      b
err.sc              pshs      b
                    lda       <inp
                    os9       I$Close
                    puls      b
err.s               leax      spath,u
                    bra       err1
err.sc.d            pshs      b
                    lda       <inp
                    os9       I$Close
                    puls      b
                    bra       err.d
err.dcc             pshs      b
                    lda       <outp
                    os9       I$Close
                    puls      b
err.dc              pshs      b
                    lda       <inp
                    os9       I$Close
                    puls      b
err.d               leax      dpath,u
err1                lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
                    rts

addbase             leax      spath,u
                    leay      ,x
ab1                 lda       ,x+
                    beq       ab2
                    cmpa      #'/
                    bne       ab1
                    leay      ,x
                    bra       ab1
ab2                 leax      dpath,u
                    bra       addent

addent              pshs      x,y
                    lbsr      strlen
                    pshs      d
                    leax      ,y
                    lbsr      strlen
                    addd      ,s++
                    cmpd      #PATHMAX-2
                    bhs       ae.long
                    ldx       ,s
                    lbsr      strlen
                    leay      d,x
                    lda       #'/
                    sta       ,y+
                    ldx       2,s
                    lbsr      strcpy
                    andcc     #^Carry
                    puls      x,y,pc
ae.long             orcc      #Carry
                    puls      x,y,pc

cutlast             pshs      x
                    lbsr      strlen
                    leax      d,x
cl1                 cmpx      ,s
                    bls       cl9
                    lda       ,-x
                    cmpa      #'/
                    bne       cl1
                    clr       ,x
cl9                 puls      x,pc

                    emod
eom                 equ       *
                    end
