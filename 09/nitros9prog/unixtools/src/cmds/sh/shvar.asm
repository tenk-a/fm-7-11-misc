* shvar.asm: sh variables

V.SET               equ       1
V.EXP               equ       2

varinit             leax      varbuf,u
                    clr       ,x
                    stx       <varend
                    ldx       <envp
                    beq       vi2
vi1                 tst       ,x
                    beq       vi2
                    lda       #V.EXP
                    bsr       varset
                    lbsr      strlen
                    leax      d,x
                    leax      1,x
                    bra       vi1
vi2                 leax      vi.path,pcr
                    ldb       #4
                    bsr       varfind
                    bcc       vi9
                    leax      vi.pathd,pcr
                    lda       #V.EXP
                    bsr       varset
vi9                 rts
vi.path             fcc       "PATH"
vi.pathd            fcn       "PATH=/bin:/usr/bin"

varfind             pshs      d,x
                    leay      varbuf,u
vf1                 tst       ,y
                    beq       vf.no
                    pshs      y
                    leay      1,y
                    ldx       2+2,s
                    ldb       1+2,s
vf2                 lda       ,x+
                    cmpa      ,y+
                    bne       vf3
                    decb
                    bne       vf2
                    lda       ,y
                    cmpa      #'=
                    bne       vf3
                    puls      y
                    andcc     #^Carry
                    puls      d,x,pc
vf3                 puls      y
                    leay      1,y
vf4                 tst       ,y+
                    bne       vf4
                    bra       vf1
vf.no               orcc      #Carry
                    puls      d,x,pc

varget              pshs      y
                    bsr       varfind
                    bcs       vg9
                    leax      1,y
vg1                 lda       ,x+
                    cmpa      #'=
                    bne       vg1
                    andcc     #^Carry
vg9                 puls      y,pc

varset              pshs      d,x,y
                    bsr       namelen
                    tstb
                    beq       vs.bad
                    lda       b,x
                    cmpa      #'=
                    bne       vs.bad
                    bsr       varfind
                    bcs       vs1
                    lda       ,y
                    anda      #V.EXP
                    ora       ,s
                    sta       ,s
                    bsr       vardel
vs1                 lbsr      strlen
                    addd      #3
                    addd      <varend
                    pshs      d
                    leay      varbuf+VARSZ,u
                    cmpy      ,s++
                    blo       vs.full
                    ldy       <varend
                    lda       ,s
                    ora       #V.SET
                    sta       ,y+
vs2                 lda       ,x+
                    sta       ,y+
                    bne       vs2
                    clr       ,y
                    sty       <varend
                    andcc     #^Carry
                    puls      d,x,y,pc
vs.bad              ldb       #E$BNam
                    bra       vs.err
vs.full             ldb       #E$MemFul
vs.err              stb       1,s
                    orcc      #Carry
                    puls      d,x,y,pc

vardel              pshs      d,x,y
                    leax      1,y
vd1                 tst       ,x+
                    bne       vd1
vd2                 cmpx      <varend
                    bhi       vd3
                    lda       ,x+
                    sta       ,y+
                    bra       vd2
vd3                 leay      -1,y
                    sty       <varend
                    puls      d,x,y,pc

varenv              pshs      d,x
                    leax      varbuf,u
ve1                 lda       ,x+
                    beq       ve8
                    bita      #V.EXP
                    beq       ve1a
                    tst       ,s
                    beq       ve2
                    ldd       ,x
                    cmpd      #"PA
                    bne       ve1a
                    ldd       2,x
                    cmpd      #"TH
                    bne       ve1a
                    lda       4,x
                    cmpa      #'=
                    beq       ve2
ve1a                tst       ,x+
                    bne       ve1a
                    bra       ve1
ve2                 cmpy      2,s
                    bhs       ve.full
                    lda       ,x+
                    sta       ,y+
                    bne       ve2
                    bra       ve1
ve8                 cmpy      2,s
                    bhs       ve.full
                    clr       ,y+
                    andcc     #^Carry
                    puls      d,x,pc
ve.full             orcc      #Carry
                    puls      d,x,pc

varlist             pshs      d,x
                    leax      varbuf,u
vl1                 lda       ,x+
                    beq       vl9
                    bita      ,s
                    bne       vl2
                    tst       ,s
                    beq       vl2
vl1a                tst       ,x+
                    bne       vl1a
                    bra       vl1
vl2                 lbsr      puts
                    lbsr      putnl
                    bra       vl1
vl9                 puls      d,x,pc

namelen             pshs      a,x
                    clrb
nl1                 lda       ,x+
                    bsr       isnamec
                    bcs       nl9
                    incb
                    bra       nl1
nl9                 puls      a,x,pc

isnamec             cmpa      #'_
                    beq       isn.y
                    cmpa      #'0
                    blo       isn.n
                    cmpa      #'9
                    bls       isn.y
isalpha             cmpa      #'_
                    beq       isn.y
                    pshs      a
                    anda      #$DF
                    cmpa      #'A
                    blo       isn.n1
                    cmpa      #'Z
                    bhi       isn.n1
                    puls      a
isn.y               andcc     #^Carry
                    rts
isn.n1              puls      a
isn.n               orcc      #Carry
                    rts
