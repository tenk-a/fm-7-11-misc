* find: walk directory trees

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
pat                 rmb       2
type                rmb       1
status              rmb       1
attr                rmb       1
npaths              rmb       1
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
wpath               rmb       PATHMAX
dent                rmb       DE.SZ
                    rmb       450
size                equ       .

name                fcs       /find/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/path.asm
                    use       lib/dir.asm
                    use       lib/getfdi.asm
                    use       lib/match.asm

dot                 fcn       "."
nname               fcn       "-name"
ntype               fcn       "-type"
nprint              fcn       "-print"

main                leay      argv,u
main1               ldx       ,y
                    beq       main3
                    lda       ,x
                    cmpa      #'-
                    beq       main3
                    leay      2,y
                    inc       <npaths
                    bra       main1
main3               pshs      y
main4               ldx       ,y++
                    beq       main6
                    leax      ,x
                    pshs      y
                    leay      nname,pcr
                    lbsr      streq
                    puls      y
                    bne       main4a
                    ldx       ,y++
                    lbeq      main.bad
                    stx       <pat
                    bra       main4
main4a              pshs      y
                    leay      ntype,pcr
                    lbsr      streq
                    puls      y
                    bne       main4b
                    ldx       ,y++
                    lbeq      main.bad
                    lda       ,x
                    cmpa      #'f
                    beq       main4c
                    cmpa      #'d
                    lbne      main.bad
main4c              sta       <type
                    bra       main4
main4b              pshs      y
                    leay      nprint,pcr
                    lbsr      streq
                    puls      y
                    lbne      main.bad
                    bra       main4
main6               puls      y
                    leay      argv,u
                    tst       <npaths
                    bne       main7
                    leax      dot,pcr
                    bsr       start1
                    bra       main9
main7               ldx       ,y++
                    beq       main9
                    lda       ,x
                    cmpa      #'-
                    beq       main9
                    pshs      y
                    bsr       start1
                    puls      y
                    bra       main7
main9               ldb       <status
                    rts
main.bad            ldb       #E$IllArg
                    lbsr      perr
                    ldb       #EXIT_FAIL
                    rts

start1              leay      wpath,u
                    lbsr      strcpy
                    leay      pathbuf,u
                    lbsr      fixpath
                    lda       #DIR.+READ.
                    os9       I$Open
                    bcs       st2
                    os9       I$Close
                    lda       #DIR.
                    sta       <attr
                    bra       st3
st2                 leax      wpath,u
                    leay      pathbuf,u
                    lbsr      fixpath
                    lda       #READ.
                    os9       I$Open
                    bcs       st.err
                    os9       I$Close
                    clr       <attr
st3                 leax      wpath,u
                    leay      ,x
st4                 lda       ,x+
                    beq       st5
                    cmpa      #'/
                    bne       st4
                    tst       ,x
                    beq       st4
                    leay      ,x
                    bra       st4
st5                 leax      ,y
                    bsr       check
                    tst       <attr
                    bpl       st9
                    lbra      walk
st.err              leax      wpath,u
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
st9                 rts

check               ldy       <pat
                    beq       ck1
                    lbsr      match
                    bne       ck9
ck1                 lda       <type
                    beq       ck3
                    cmpa      #'d
                    bne       ck2
                    tst       <attr
                    bpl       ck9
                    bra       ck3
ck2                 tst       <attr
                    bmi       ck9
ck3                 leax      wpath,u
                    lbsr      puts
                    lbsr      putnl
ck9                 rts

walk                leax      wpath,u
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
                    lbsr      strcpy
                    lda       2,s
                    leax      attr,u
                    leay      dent+DE.LSN,u
                    ldb       #1
                    lbsr      getfdi
                    leax      dent,u
                    bsr       check
                    tst       <attr
                    bpl       wk3
                    bsr       walk
wk3                 ldy       ,s
                    clr       ,y
                    bra       wk1
wk8                 cmpb      #E$EOF
                    beq       wk9
                    leax      wpath,u
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
wk9                 leas      2,s
                    puls      a
                    os9       I$Close
                    rts
wk.err              leax      wpath,u
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
                    rts

strcpy              pshs      a,x,y
sc1                 lda       ,x+
                    sta       ,y+
                    bne       sc1
                    puls      a,x,y,pc
streq               pshs      x,y
se1                 lda       ,x+
                    cmpa      ,y+
                    bne       se9
                    tsta
                    bne       se1
se9                 puls      x,y,pc

                    emod
eom                 equ       *
                    end
