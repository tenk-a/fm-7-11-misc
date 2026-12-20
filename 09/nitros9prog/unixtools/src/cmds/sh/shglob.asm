* shglob.asm: file name patterns

glob                pshs      x,y
                    ldx       <wstart
                    leay      globpat,u
                    lbsr      strcpy
                    leax      -1,x
                    stx       <tokw
                    clr       <ngl
                    leax      globbuf,u
                    stx       <glnext
                    leax      globpat,u
                    leay      ,x
                    ldd       #0
                    pshs      d
gl1                 lda       ,y+
                    beq       gl2
                    cmpa      #'/
                    bne       gl1
                    leay      -1,y
                    sty       ,s
                    leay      1,y
                    bra       gl1
gl2                 puls      y
                    cmpy      #0
                    bne       gl3
                    leax      gldot,pcr
                    stx       <gldir
                    leax      globpat,u
                    stx       <glpat
                    clr       <glpre
                    bra       gl4
gl3                 clr       ,y+
                    sty       <glpat
                    leax      globpat,u
                    stx       <gldir
                    lda       #1
                    sta       <glpre
                    tst       ,x
                    bne       gl4
                    leax      glroot,pcr
                    stx       <gldir
gl4                 ldx       <gldir
                    leay      pathbuf,u
                    lbsr      fixpath
                    lda       #DIR.+READ.
                    os9       I$Open
                    bcs       gl.none
                    pshs      a
gl5                 lda       ,s
                    leax      dent,u
                    lbsr      readdir
                    bcs       gl8
                    lda       ,x
                    cmpa      #'.
                    bne       gl6
                    ldy       <glpat
                    cmpa      ,y
                    bne       gl5
                    tst       1,x
                    beq       gl5
                    ldd       ,x
                    cmpd      #"..
                    bne       gl6
                    tst       2,x
                    beq       gl5
gl6                 ldy       <glpat
                    lbsr      match
                    bne       gl5
                    bsr       gladd
                    bra       gl5
gl8                 puls      a
                    os9       I$Close
                    tst       <ngl
                    beq       gl.none
                    lbsr      glsort
                    clrb
gl9                 cmpb      <ngl
                    bhs       gl.end
                    pshs      b
                    leax      glptr,u
                    aslb
                    ldx       b,x
                    lda       #T.WORD
                    lbsr      emit
                    lbsr      emits
                    clra
                    lbsr      emit
                    puls      b
                    incb
                    bra       gl9
gl.none             lda       #T.WORD
                    lbsr      emit
                    leax      globpat,u
                    tst       <glpre
                    beq       gln1
                    ldy       <glpat
                    clr       -1,y
                    lda       #'/
                    sta       -1,y
gln1                tst       ,x
                    bne       gln2
                    lda       #'/
                    sta       ,x
gln2                lbsr      emits
                    clra
                    lbsr      emit
gl.end              puls      x,y,pc
gldot               fcn       "."
glroot              fcn       "/"

gladd               pshs      x
                    lda       <ngl
                    cmpa      #MAXGL
                    bhs       gla9
                    lbsr      strlen
                    addd      #2
                    tst       <glpre
                    beq       gla1
                    pshs      d
                    ldx       <gldir
                    lbsr      strlen
                    addd      ,s++
gla1                addd      <glnext
                    pshs      d
                    leay      globbuf+GLSZ,u
                    cmpy      ,s++
                    blo       gla9
                    ldy       <glnext
                    ldb       <ngl
                    leax      glptr,u
                    aslb
                    sty       b,x
                    inc       <ngl
                    tst       <glpre
                    beq       gla2
                    ldx       <gldir
                    lda       ,x
                    cmpa      #'/
                    bne       gla1a
                    tst       1,x
                    beq       gla1b
gla1a               lbsr      strcpy
                    lbsr      strlen
                    leay      d,y
gla1b               lda       #'/
                    sta       ,y+
gla2                ldx       ,s
                    lbsr      strcpy
                    lbsr      strlen
                    leay      d,y
                    leay      1,y
                    sty       <glnext
gla9                puls      x,pc

glsort              ldb       #1
gs1                 cmpb      <ngl
                    bhs       gs9
                    pshs      b
                    leax      glptr,u
                    aslb
                    abx
                    ldy       ,x
gs2                 pshs      x
                    leax      glptr,u
                    cmpx      ,s
                    puls      x
                    beq       gs4
                    pshs      x,y
                    ldx       -2,x
                    lbsr      strcmp
                    puls      x,y
                    bls       gs4
                    ldd       -2,x
                    std       ,x
                    leax      -2,x
                    bra       gs2
gs4                 sty       ,x
                    puls      b
                    incb
                    bra       gs1
gs9                 rts

strcmp              pshs      x,y
scm1                lda       ,x+
                    cmpa      ,y+
                    bne       scm9
                    tsta
                    bne       scm1
scm9                puls      x,y,pc
