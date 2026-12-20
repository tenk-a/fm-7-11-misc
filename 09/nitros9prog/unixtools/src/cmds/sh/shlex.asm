* shlex.asm: a line into tokens

lex                 leay      tokbuf,u
                    sty       <tokw
                    clr       <tokov
                    clr       <lexmore
lx1                 lda       ,x
                    cmpa      #C$SPAC
                    beq       lx.sk
                    cmpa      #9
                    beq       lx.sk
                    lbsr      lineend
                    beq       lx.end
                    cmpa      #'#
                    beq       lx.end
                    cmpa      #'|
                    bne       lx2
                    ldb       #T.PIPE
                    lda       1,x
                    cmpa      #'|
                    bne       lx.op1
                    ldb       #T.OR
                    bra       lx.op2
lx2                 cmpa      #'&
                    bne       lx3
                    ldb       #T.AMP
                    lda       1,x
                    cmpa      #'&
                    bne       lx.op1
                    ldb       #T.AND
                    bra       lx.op2
lx3                 ldb       #T.SEMI
                    cmpa      #';
                    beq       lx.op1
                    ldb       #T.LT
                    cmpa      #'<
                    beq       lx.op1
                    cmpa      #'>
                    bne       lx6
                    ldb       #T.GTGT
                    lda       1,x
                    cmpa      #'>
                    beq       lx.op2
                    cmpa      #'&
                    bne       lx5
                    ldb       #T.O2ERR
                    lda       2,x
                    cmpa      #'2
                    beq       lx.op3
lx5                 ldb       #T.GT
                    bra       lx.op1
lx6                 cmpa      #'2
                    bne       lx.word
                    lda       1,x
                    cmpa      #'>
                    bne       lx.word
                    ldb       #T.ERRAPP
                    lda       2,x
                    cmpa      #'>
                    beq       lx.op3
                    cmpa      #'&
                    bne       lx6a
                    ldb       #T.ERR2O
                    lda       3,x
                    cmpa      #'1
                    beq       lx.op4
lx6a                ldb       #T.ERR
                    bra       lx.op2
lx.op4              leax      1,x
lx.op3              leax      1,x
lx.op2              leax      1,x
lx.op1              leax      1,x
                    tfr       b,a
                    lbsr      emit
                    cmpa      #T.SEMI
                    beq       lx.more
                    cmpa      #T.AMP
                    beq       lx.more
                    cmpa      #T.AND
                    beq       lx.more
                    cmpa      #T.OR
                    bne       lx1
lx.more             inc       <lexmore
                    bra       lx.end
lx.sk               leax      1,x
                    bra       lx1
lx.end              lda       #T.END
                    lbsr      emit
                    tst       <tokov
                    bne       lx.ov
                    andcc     #^Carry
                    rts
lx.ov               orcc      #Carry
                    rts

lx.word             lda       #T.WORD
                    lbsr      emit
                    ldd       <tokw
                    std       <wstart
                    clr       <inq
                    clr       <wglob
                    clr       <wnosp
                    lda       ,x
                    lbsr      isalpha
                    bcs       lw.tl
                    lbsr      namelen
                    lda       b,x
                    cmpa      #'=
                    bne       lw.tl
                    inc       <wnosp
lw.tl               lda       ,x
                    cmpa      #'~
                    bne       lw1
                    lda       1,x
                    cmpa      #'/
                    beq       lw0
                    lbsr      wordend
                    bne       lw1
lw0                 leax      1,x
                    pshs      x
                    leax      homenm,pcr
                    ldb       #4
                    lbsr      varget
                    bcs       lw0a
                    lbsr      emits
lw0a                puls      x
lw1                 lda       ,x
                    lbsr      wordend
                    beq       lw.end
                    leax      1,x
                    cmpa      #'\
                    bne       lw2
                    inc       <inq
                    lda       ,x
                    lbsr      lineend
                    beq       lw1
                    leax      1,x
                    lbsr      emit
                    bra       lw1
lw2                 cmpa      #''
                    bne       lw3
                    inc       <inq
lw2a                lda       ,x
                    lbsr      lineend
                    beq       lw1
                    leax      1,x
                    cmpa      #''
                    beq       lw1
                    lbsr      emit
                    bra       lw2a
lw3                 cmpa      #'"
                    bne       lw4
                    inc       <inq
lw3a                lda       ,x
                    lbsr      lineend
                    beq       lw1
                    leax      1,x
                    cmpa      #'"
                    beq       lw1
                    cmpa      #'$
                    beq       lw3d
                    cmpa      #'`
                    beq       lw3q
                    cmpa      #'\
                    bne       lw3c
                    lda       ,x
                    cmpa      #'\
                    beq       lw3b
                    cmpa      #'"
                    beq       lw3b
                    cmpa      #'$
                    beq       lw3b
                    lda       #'\
                    bra       lw3c
lw3b                leax      1,x
lw3c                lbsr      emit
                    bra       lw3a
lw3d                leax      -1,x
                    lbsr      dollar
                    bra       lw3a
lw3q                leax      -1,x
                    lbsr      cs.quote
                    bra       lw3a
lw4                 cmpa      #'$
                    bne       lw4a
                    leax      -1,x
                    bsr       lw.split
                    lbsr      dollar
                    clr       <wsplit
                    bra       lw1
lw4a                cmpa      #'`
                    bne       lw5
                    leax      -1,x
                    bsr       lw.split
                    lbsr      cs.quote
                    clr       <wsplit
                    bra       lw1
lw.split            tst       <wnosp
                    bne       lws9
                    inc       <wsplit
lws9                rts
lw5                 cmpa      #'*
                    beq       lw5a
                    cmpa      #'?
                    beq       lw5a
                    cmpa      #'[
                    bne       lw5b
lw5a                inc       <wglob
lw5b                lbsr      emit
                    bra       lw1
lw.end              clra
                    lbsr      emit
                    ldd       <wstart
                    tst       <inq
                    bne       lw8
                    addd      #1
                    cmpd      <tokw
                    bne       lw8
                    subd      #2
                    std       <tokw
                    bra       lw9
lw8                 tst       <wglob
                    beq       lw9
                    tst       <tokov
                    bne       lw9
                    lbsr      glob
lw9                 lbra      lx1

lineend             tsta
                    beq       le9
                    cmpa      #C$CR
                    beq       le9
                    cmpa      #C$LF
le9                 rts

wordend             bsr       lineend
                    beq       we9
                    cmpa      #C$SPAC
                    beq       we9
                    cmpa      #9
                    beq       we9
                    cmpa      #'|
                    beq       we9
                    cmpa      #'&
                    beq       we9
                    cmpa      #';
                    beq       we9
                    cmpa      #'<
                    beq       we9
                    cmpa      #'>
we9                 rts

emit                tst       <wsplit
                    beq       em.raw
                    cmpa      #C$SPAC
                    beq       em.sp
                    cmpa      #9
                    beq       em.sp
                    cmpa      #C$CR
                    beq       em.sp
                    cmpa      #C$LF
                    beq       em.sp
em.raw              pshs      x
                    ldx       <tokw
                    pshs      x
                    leax      tokbuf+TOKSZ-2,u
                    cmpx      ,s++
                    bls       em.ov
                    ldx       <tokw
                    sta       ,x+
                    stx       <tokw
                    puls      x,pc
em.ov               inc       <tokov
                    puls      x,pc
em.sp               pshs      d
                    ldd       <tokw
                    cmpd      <wstart
                    beq       em.sp9
                    clra
                    bsr       em.raw
                    lda       #T.WORD
                    bsr       em.raw
                    ldd       <tokw
                    std       <wstart
                    clr       <inq
em.sp9              puls      d,pc

emits               pshs      a,x
ems1                lda       ,x+
                    beq       ems9
                    bsr       emit
                    bra       ems1
ems9                puls      a,x,pc

emitnum             pshs      x
                    lbsr      utoa
                    bsr       emits
                    puls      x,pc

dollar              lda       1,x
                    cmpa      #'(
                    lbeq      cs.paren
                    cmpa      #'{
                    beq       dl.br
                    cmpa      #'?
                    beq       dl.st
                    cmpa      #'$
                    beq       dl.pid
                    cmpa      #'#
                    beq       dl.cnt
                    cmpa      #'!
                    beq       dl.bg
                    cmpa      #'*
                    beq       dl.all
                    cmpa      #'@
                    beq       dl.all
                    cmpa      #'0
                    blo       dl.n
                    cmpa      #'9
                    bls       dl.pos
dl.n                lbsr      isalpha
                    bcs       dl.lit
                    leax      1,x
                    bsr       dl.var
                    rts
dl.br               leax      2,x
                    bsr       dl.var
                    lda       ,x
                    cmpa      #'}
                    bne       dl.br9
                    leax      1,x
dl.br9              rts
dl.lit              lda       #'$
                    leax      1,x
                    bra       emit
dl.st               leax      2,x
                    ldb       <status
                    clra
                    bra       emitnum
dl.pid              leax      2,x
                    pshs      y
                    os9       F$ID
                    puls      y
                    tfr       a,b
                    clra
                    bra       emitnum
dl.bg               leax      2,x
                    ldb       <lastbg
                    clra
                    lbra      emitnum
dl.cnt              leax      2,x
                    ldb       <posc
                    clra
                    bra       emitnum
dl.pos              suba      #'0
                    leax      2,x
                    pshs      x
                    tsta
                    bne       dl.p1
                    ldx       <pos0
                    bra       dl.p2
dl.p1               cmpa      <posc
                    bhi       dl.p9
                    deca
                    asla
                    ldx       <posv
                    ldx       a,x
dl.p2               bsr       emits
dl.p9               puls      x,pc
dl.all              leax      2,x
                    pshs      x,y
                    ldy       <posv
                    ldb       <posc
                    beq       dl.a9
dl.a1               ldx       ,y++
                    bsr       emits
                    decb
                    beq       dl.a9
                    lda       #C$SPAC
                    lbsr      emit
                    bra       dl.a1
dl.a9               puls      x,y,pc
dl.var              lbsr      namelen
                    pshs      x
                    abx
                    pshs      x
                    ldx       2,s
                    lbsr      varget
                    bcs       dl.v9
                    bsr       emits
dl.v9               puls      x
                    leas      2,s
                    rts
