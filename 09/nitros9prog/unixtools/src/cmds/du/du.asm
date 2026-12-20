* du: disk usage

                    use       unixtools.inc

edition             set       1

ARGMAX              set       64
FDN                 set       FD.SIZ+4

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
                    use       lib/dirvar.asm
o.a                 rmb       1
o.s                 rmb       1
status              rmb       1
depth               rmb       1
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
wpath               rmb       PATHMAX
dent                rmb       DE.SZ
fd                  rmb       FDN
                    rmb       450
size                equ       .

name                fcs       /du/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/path.asm
                    use       lib/opt.asm
                    use       lib/dir.asm
                    use       lib/getfdi.asm

opttab              fcb       'a,o.a
                    fcb       's,o.s
                    fcb       0
dot                 fcn       "."

main                leay      opttab,pcr
                    lbsr      options
                    lbcs      main.e
                    leay      ,x
                    tst       <argc
                    bne       main1
                    leax      dot,pcr
                    bsr       du1
                    bra       main9
main1               ldx       ,y++
                    beq       main9
                    pshs      y
                    bsr       du1
                    puls      y
                    bra       main1
main9               ldb       <status
                    rts
main.e              ldb       #EXIT_FAIL
                    rts

du1                 leay      wpath,u
du1a                lda       ,x+
                    sta       ,y+
                    bne       du1a
                    clr       <depth
                    leax      wpath,u
                    leay      pathbuf,u
                    lbsr      fixpath
                    pshs      x
                    lda       #DIR.+READ.
                    os9       I$Open
                    puls      x
                    bcc       du2
                    lda       #READ.
                    os9       I$Open
                    bcs       du.err
du2                 pshs      a
                    leax      fd,u
                    ldy       #FDN
                    ldb       #SS.FD
                    os9       I$GetStt
                    puls      a
                    pshs      cc
                    os9       I$Close
                    puls      cc
                    bcs       du.err
                    lbsr      sectors
                    tst       fd+FD.ATT,u
                    bpl       du3
                    lbsr      walk
du3                 lbra      show
du.err              leax      wpath,u
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
                    rts

walk                pshs      d
                    leax      wpath,u
                    leay      pathbuf,u
                    lbsr      fixpath
                    lda       #DIR.+READ.
                    os9       I$Open
                    bcs       wk.err
                    pshs      a
                    leax      wpath,u
                    lbsr      strlen
                    leay      d,x
                    pshs      y
                    inc       <depth
wk1                 lda       2,s
                    leax      dent,u
                    lbsr      readdir
                    bcs       wk8
                    lda       ,x
                    cmpa      #'.
                    bne       wk2
                    lda       1,x
                    beq       wk1
                    cmpa      #'.
                    bne       wk2
                    tst       2,x
                    beq       wk1
wk2                 lbsr      strlen
                    addd      ,s
                    pshs      d
                    leay      wpath+PATHMAX-2,u
                    cmpy      ,s++
                    bls       wk1
                    ldy       ,s
                    lda       #'/
                    sta       ,y+
wk2a                lda       ,x+
                    sta       ,y+
                    bne       wk2a
                    lda       2,s
                    leax      fd,u
                    leay      dent+DE.LSN,u
                    ldb       #FDN
                    lbsr      getfdi
                    bsr       sectors
                    tst       fd+FD.ATT,u
                    bpl       wk3
                    bsr       walk
                    bra       wk4
wk3                 tst       <o.a
                    beq       wk4
                    tst       <o.s
                    bne       wk4
                    bsr       show
wk4                 addd      3,s
                    std       3,s
                    ldy       ,s
                    clr       ,y
                    bra       wk1
wk8                 dec       <depth
                    leas      2,s
                    puls      a
                    os9       I$Close
                    puls      d
                    tst       <depth
                    beq       wk9
                    tst       <o.s
                    bne       wk9
                    bsr       show
wk9                 rts
wk.err              leax      wpath,u
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
                    puls      d,pc

sectors             ldd       fd+FD.SIZ+1,u
                    tst       fd+FD.SIZ+3,u
                    beq       sc1
                    addd      #1
sc1                 addd      #1
                    rts

show                pshs      d
                    addd      #3
                    lsra
                    rorb
                    lsra
                    rorb
                    clr       <putw
                    lbsr      putu
                    lda       #9
                    lbsr      putc
                    leax      wpath,u
                    lbsr      puts
                    lbsr      putnl
                    puls      d,pc

                    emod
eom                 equ       *
                    end
