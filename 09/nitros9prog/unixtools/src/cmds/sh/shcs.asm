* shcs.asm: command substitution: $(...) and `...`

cs.paren            leax      2,x
                    leay      csbuf,u
                    clrb
                    pshs      b
csp1                lda       ,x
                    lbsr      lineend
                    beq       csp9
                    leax      1,x
                    tst       ,s
                    bne       csp4
                    cmpa      #''
                    beq       csp3
                    cmpa      #'"
                    beq       csp3
                    cmpa      #'(
                    bne       csp2
                    incb
                    bra       csp5
csp2                cmpa      #')
                    bne       csp5
                    tstb
                    beq       csp9
                    decb
                    bra       csp5
csp3                sta       ,s
                    bra       csp5
csp4                cmpa      ,s
                    bne       csp5
                    clr       ,s
csp5                pshs      y
                    leay      csbuf+LINESZ-2,u
                    cmpy      ,s
                    puls      y
                    bls       csp1
                    sta       ,y+
                    bra       csp1
csp9                leas      1,s
                    clr       ,y
                    bra       csrun

cs.quote            leax      1,x
                    leay      csbuf,u
csq1                lda       ,x
                    lbsr      lineend
                    beq       csq9
                    leax      1,x
                    cmpa      #'`
                    beq       csq9
                    pshs      y
                    leay      csbuf+LINESZ-2,u
                    cmpy      ,s
                    puls      y
                    bls       csq1
                    sta       ,y+
                    bra       csq1
csq9                clr       ,y

csrun               pshs      x
                    leax      pipen,pcr
                    lda       #UPDAT.
                    os9       I$Open
                    lbcs      cs.err
                    pshs      a
                    leay      parbuf,u
                    ldd       #"-c
                    std       ,y++
                    lda       #C$SPAC
                    sta       ,y+
                    pshs      a
                    lda       #'"
                    sta       ,y+
                    puls      a
                    leax      csbuf,u
cs1                 lda       ,x+
                    beq       cs2
                    cmpa      #'"
                    beq       cs1e
                    cmpa      #'\
                    beq       cs1e
                    cmpa      #'$
                    bne       cs1s
cs1e                ldb       #'\
                    stb       ,y+
cs1s                sta       ,y+
                    bra       cs1
cs2                 lda       #'"
                    sta       ,y+
                    lda       #C$CR
                    sta       ,y+
                    leax      parbuf+PARSZ,u
                    clra
                    lbsr      varenv
                    tfr       y,d
                    pshs      d
                    leax      parbuf,u
                    tfr       x,d
                    pshs      d
                    ldd       2,s
                    subd      ,s++
                    std       <parlen
                    leas      2,s
                    lda       ,s
                    ldb       #STDOUT
                    lbsr      redir
                    lbsr      flush
                    leax      shname,pcr
                    lbsr      fork1
                    pshs      cc,a
                    lbsr      resio
                    puls      cc,a
                    bcs       cs.ferr
                    sta       <cspid
                    clr       <cspend
cs3                 lda       ,s
                    leax      cwdbuf,u
                    ldy       #PATHMAX
                    os9       I$Read
                    bcs       cs6
                    tfr       y,d
                    leax      cwdbuf,u
                    leay      d,x
cs4                 pshs      y
                    cmpx      ,s++
                    bhs       cs3
                    lda       ,x+
                    cmpa      #C$CR
                    beq       cs5
                    cmpa      #C$LF
                    beq       cs5
                    tst       <cspend
                    beq       cs4a
                    pshs      a
cs4b                lda       #C$SPAC
                    lbsr      emit
                    dec       <cspend
                    bne       cs4b
                    puls      a
cs4a                lbsr      emit
                    bra       cs4
cs5                 inc       <cspend
                    bra       cs4
cs6                 puls      a
                    os9       I$Close
cs7                 os9       F$Wait
                    bcs       cs9
                    cmpa      <cspid
                    bne       cs7
                    stb       <status
cs9                 puls      x,pc
cs.ferr             ldx       #0
                    lbsr      perr
                    puls      a
                    os9       I$Close
                    puls      x,pc
cs.err              ldx       #0
                    lbsr      perr
                    puls      x,pc
