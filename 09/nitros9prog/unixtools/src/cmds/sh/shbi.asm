* shbi.asm: built in commands

builtin             ldx       cmdv,u
                    leay      bitab,pcr
bi1                 tst       ,y
                    beq       bi.no
                    lbsr      streq
                    beq       bi2
bi1a                tst       ,y+
                    bne       bi1a
                    leay      2,y
                    bra       bi1
bi2                 tst       ,y+
                    bne       bi2
                    ldd       ,y
                    leay      d,y
                    lda       <status
                    sta       <oldst
                    clr       <status
                    jsr       ,y
                    lbsr      flush
                    andcc     #^Carry
                    rts
bi.no               orcc      #Carry
                    rts

bitab               fcn       "cd"
                    fdb       bi.cd-*
                    fcn       "chx"
                    fdb       bi.chx-*
                    fcn       "export"
                    fdb       bi.exp-*
                    fcn       "unset"
                    fdb       bi.uns-*
                    fcn       "set"
                    fdb       bi.set-*
                    fcn       "exit"
                    fdb       bi.exit-*
                    fcn       "."
                    fdb       bi.dot-*
                    fcn       "pwd"
                    fdb       bi.pwd-*
                    fcn       "read"
                    fdb       bi.read-*
                    fcn       "return"
                    fdb       bi.ret-*
                    fcb       0

bi.cd               ldx       cmdv+2,u
                    bne       cd1
                    leax      homenm,pcr
                    ldb       #4
                    lbsr      varget
                    bcc       cd1
                    leax      rootnm,pcr
cd1                 lda       #READ.
                    bsr       cd2
                    bcs       cd9
                    lbra      newpwd
cd2                 pshs      a,x
                    leay      pathbuf,u
                    lbsr      fixpath
                    lda       ,s
                    os9       I$ChgDir
                    puls      a,x
                    bcc       cd9
bi.err              lbsr      perr
                    lda       #1
                    sta       <status
                    orcc      #Carry
cd9                 rts
homenm              fcc       "HOME"
rootnm              fcn       "/"

bi.chx              ldx       cmdv+2,u
                    beq       bi.usage
                    lda       #EXEC.
                    bsr       cd2
                    tst       <status
                    bne       cd9
                    leay      tmpbuf,u
                    leax      pathnm2,pcr
                    lbsr      strcpy
                    leay      5,y
                    ldx       cmdv+2,u
chx1                lda       ,x+
                    sta       ,y+
                    beq       chx2
                    pshs      y
                    leay      tmpbuf+PATHMAX-2,u
                    cmpy      ,s
                    puls      y
                    bhi       chx1
                    clr       ,y
                    bra       chx4
chx2                leay      -1,y
                    leax      pathnm,pcr
                    ldb       #4
                    lbsr      varget
                    bcs       chx4
chx3                lda       ,x+
                    beq       chx4
                    cmpa      #':
                    bne       chx3
                    leax      -1,x
chx3a               lda       ,x+
                    sta       ,y+
                    beq       chx4
                    pshs      y
                    leay      tmpbuf+PATHMAX-1,u
                    cmpy      ,s
                    puls      y
                    bhi       chx3a
                    clr       -1,y
chx4                leax      tmpbuf,u
                    lda       #V.EXP
                    lbsr      varset
                    bcs       bi.err0
                    rts
pathnm2             fcn       "PATH="
bi.usage            ldb       #E$IllArg
bi.err0             ldx       cmdv,u
                    bra       bi.err

bi.exp              leay      cmdv+2,u
                    ldx       ,y
                    bne       exp1
                    lda       #V.EXP
                    lbra      varlist
exp1                ldx       ,y++
                    beq       exp9
                    lbsr      namelen
                    tstb
                    beq       exp.bad
                    lda       b,x
                    beq       exp2
                    cmpa      #'=
                    bne       exp.bad
                    lda       #V.EXP
                    lbsr      varset
                    bcs       exp.e
                    bra       exp1
exp2                pshs      y
                    lbsr      varfind
                    bcs       exp3
                    lda       ,y
                    ora       #V.EXP
                    sta       ,y
                    puls      y
                    bra       exp1
exp3                puls      y
                    pshs      x,y
                    leay      tmpbuf,u
                    lbsr      strcpy
                    lbsr      strlen
                    leay      d,y
                    ldd       #'=*256
                    std       ,y
                    leax      tmpbuf,u
                    lda       #V.EXP
                    lbsr      varset
                    puls      x,y
                    bcs       exp.e
                    bra       exp1
exp.bad             ldb       #E$BNam
exp.e               lbsr      perr
                    lda       #1
                    sta       <status
                    bra       exp1
exp9                rts

bi.uns              leax      cmdv+2,u
                    pshs      x
uns1                ldx       [,s]
                    beq       uns9
                    lbsr      namelen
                    lbsr      varfind
                    bcs       uns2
                    lbsr      vardel
uns2                ldx       ,s
                    leax      2,x
                    stx       ,s
                    bra       uns1
uns9                puls      x,pc

bi.pwd              leax      pwdnm,pcr
                    ldb       #3
                    lbsr      varget
                    bcs       pwd9
                    lbsr      puts
                    lbsr      putnl
pwd9                rts

bi.read             leax      tmpbuf,u
                    ldy       #PATHMAX-1
                    clra
                    lbsr      rdln
                    bcc       rdl1
                    lda       #1
                    sta       <status
                    rts
rdl1                leay      cmdv+2,u
rdl2                ldx       ,y++
                    beq       rdl9
                    pshs      y
                    ldy       -2,y
                    pshs      x
                    leax      parbuf,u
                    exg       x,y
rdl3                lda       ,x+
                    sta       ,y+
                    bne       rdl3
                    lda       #'=
                    sta       -1,y
                    puls      x
                    ldx       <rdp
                    bne       rdl4
                    leax      tmpbuf,u
rdl4                lda       ,x
                    cmpa      #C$SPAC
                    beq       rdl4a
                    cmpa      #9
                    bne       rdl5
rdl4a               leax      1,x
                    bra       rdl4
rdl5                ldd       [,s]
                    beq       rdl7
rdl6                lda       ,x
                    beq       rdl8
                    cmpa      #C$CR
                    beq       rdl8
                    cmpa      #C$LF
                    beq       rdl8
                    cmpa      #C$SPAC
                    beq       rdl8
                    cmpa      #9
                    beq       rdl8
                    sta       ,y+
                    leax      1,x
                    bra       rdl6
rdl7                lda       ,x+
                    beq       rdl8
                    cmpa      #C$CR
                    beq       rdl8
                    cmpa      #C$LF
                    beq       rdl8
                    sta       ,y+
                    bra       rdl7
rdl8                clr       ,y
                    stx       <rdp
                    leax      parbuf,u
                    clra
                    lbsr      varset
                    puls      y
                    bra       rdl2
rdl9                clr       <rdp
                    clr       <rdp+1
                    rts

bi.set              clra
                    lbra      varlist

bi.exit             ldx       cmdv+2,u
                    beq       exit1
                    lbsr      atou
                    stb       <status
                    bra       exit2
exit1               lda       <oldst
                    sta       <status
exit2               inc       <quit
                    rts

bi.ret              inc       <ret
                    ldx       cmdv+2,u
                    bne       ret1
                    lda       <oldst
                    sta       <status
                    rts
ret1                lbsr      atou
                    stb       <status
                    rts

bi.dot              ldx       cmdv+2,u
                    beq       bi.usage
                    pshs      x
                    leay      pathbuf,u
                    lbsr      fixpath
                    lda       #READ.
                    os9       I$Open
                    puls      x
                    lbcs      bi.err
                    lbra      pushin
