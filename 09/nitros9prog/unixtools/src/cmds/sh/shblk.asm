* shblk.asm: if, while, until, for

K.IF                equ       1
K.THEN              equ       2
K.ELIF              equ       3
K.ELSE              equ       4
K.FI                equ       5
K.WHILE             equ       6
K.UNTIL             equ       7
K.DO                equ       8
K.DONE              equ       9
K.FOR               equ       10
K.BREAK             equ       11
K.CONT              equ       12
K.CASE              equ       13
K.ESAC              equ       14
K.LBRACE            equ       15
K.RBRACE            equ       16
K.PAT               equ       17
K.DSEMI             equ       18
K.FUNC              equ       19

kwtab               fcn       "if"
                    fcn       "then"
                    fcn       "elif"
                    fcn       "else"
                    fcn       "fi"
                    fcn       "while"
                    fcn       "until"
                    fcn       "do"
                    fcn       "done"
                    fcn       "for"
                    fcn       "break"
                    fcn       "continue"
                    fcn       "case"
                    fcn       "esac"
                    fcn       "{"
                    fcn       "}"
                    fcb       0

keyword             pshs      b,x
kw0                 lda       ,x
                    cmpa      #C$SPAC
                    beq       kw0a
                    cmpa      #9
                    bne       kw1
kw0a                leax      1,x
                    bra       kw0
kw1                 stx       1,s
                    leay      kwtab,pcr
                    clrb
kw2                 incb
                    tst       ,y
                    beq       kw.no
                    ldx       1,s
kw3                 lda       ,y+
                    beq       kw5
                    cmpa      ,x+
                    beq       kw3
kw4                 tst       ,y+
                    bne       kw4
                    bra       kw2
kw5                 lda       ,x
                    beq       kw6
                    cmpa      #C$SPAC
                    beq       kw6
                    cmpa      #9
                    beq       kw6
                    cmpa      #';
                    beq       kw6
                    cmpa      #C$CR
                    beq       kw6
                    cmpa      #C$LF
                    bne       kw2
kw6                 leay      ,x
                    tfr       b,a
                    puls      b,x,pc
kw.no               clra
                    puls      b,x,pc

blkstart            pshs      y
                    lbsr      isfdef
                    bne       bs.y
                    bsr       keyword
                    cmpa      #K.IF
                    beq       bs.y
                    cmpa      #K.WHILE
                    beq       bs.y
                    cmpa      #K.UNTIL
                    beq       bs.y
                    cmpa      #K.FOR
                    beq       bs.y
                    cmpa      #K.CASE
                    beq       bs.y
                    clra
                    puls      y,pc
bs.y                lda       #1
                    puls      y,pc

blkadd              pshs      x,y
ba1                 ldx       ,s
ba1a                lda       ,x
                    cmpa      #C$SPAC
                    beq       ba1b
                    cmpa      #9
                    bne       ba1c
ba1b                leax      1,x
                    bra       ba1a
ba1c                stx       ,s
                    lbsr      lineend
                    lbeq      ba9
                    cmpa      #';
                    bne       ba1d
                    ldb       1,x
                    cmpb      #';
                    bne       ba1e
                    lda       #';
                    sta       <stpre
                    clra
                    lbsr      stadd
                    leax      2,x
                    stx       ,s
                    inc       <casep
                    bra       ba1
ba1d                tst       <casep
                    beq       ba2
                    cmpa      #'#
                    beq       ba2
                    lbsr      keyword
                    cmpa      #K.ESAC
                    beq       ba2
                    lbsr      cpat
                    stx       ,s
                    bra       ba1
ba1e                cmpa      #';
                    bne       ba2
                    leax      1,x
                    stx       ,s
                    bra       ba1
ba2                 cmpa      #'#
                    lbeq      ba9
                    lbsr      isfdef
                    beq       ba2f
                    lda       #1
                    sta       <stpre
                    tfr       b,a
                    lbsr      stadd
                    inc       <bdepth
                    leax      ,y
                    stx       ,s
                    lbra      ba1
ba2f                lbsr      keyword
                    cmpa      #K.CASE
                    bne       ba2a
                    lbsr      ccase
                    stx       ,s
                    lbra      ba1
ba2a                cmpa      #K.THEN
                    beq       ba3
                    cmpa      #K.ELSE
                    beq       ba3
                    cmpa      #K.DO
                    beq       ba3
                    cmpa      #K.LBRACE
                    bne       ba4
ba3                 pshs      a
                    tfr       y,d
                    subd      1,s
                    tfr       b,a
                    puls      b
                    pshs      b
                    ldx       1,s
                    lbsr      stadd
                    puls      a
                    sty       ,s
                    bra       ba1
ba4                 pshs      a
                    clrb
ba5                 lda       ,x
                    lbsr      lineend
                    beq       ba7
                    tstb
                    bne       ba6
                    cmpa      #';
                    beq       ba7
                    cmpa      #''
                    beq       ba5q
                    cmpa      #'"
                    beq       ba5q
                    cmpa      #'\
                    bne       ba5n
                    leax      1,x
                    lda       ,x
                    lbsr      lineend
                    beq       ba7
                    bra       ba5n
ba5q                tfr       a,b
                    bra       ba5n
ba6                 pshs      b
                    cmpa      ,s+
                    bne       ba5n
                    clrb
ba5n                leax      1,x
                    bra       ba5
ba7                 pshs      x
                    tfr       x,d
                    subd      3,s
                    tfr       b,a
                    ldx       3,s
                    lbsr      stadd
                    puls      x
                    puls      a
                    cmpa      #K.IF
                    beq       ba8i
                    cmpa      #K.WHILE
                    beq       ba8i
                    cmpa      #K.UNTIL
                    beq       ba8i
                    cmpa      #K.FOR
                    beq       ba8i
                    cmpa      #K.FI
                    beq       ba8d
                    cmpa      #K.ESAC
                    bne       ba8c
                    clr       <casep
                    bra       ba8d
ba8c                cmpa      #K.RBRACE
                    beq       ba8d
                    cmpa      #K.DONE
                    bne       ba8
ba8d                dec       <bdepth
                    bra       ba8
ba8i                inc       <bdepth
ba8                 ldd       ,x
                    cmpd      #$3B3B
                    beq       ba8a
                    cmpa      #';
                    bne       ba8a
                    leax      1,x
ba8a                stx       ,s
                    lbra      ba1
ba9                 puls      x,y,pc

stadd               pshs      d,x,y
                    ldb       <nst
                    cmpb      #MAXST
                    bhs       sa.full
                    ldy       <bnext
                    tfr       a,b
                    clra
                    leay      d,y
                    leay      2,y
                    pshs      y
                    leay      blkbuf+BLKSZ,u
                    cmpy      ,s++
                    blo       sa.full
                    ldy       <bnext
                    ldb       <nst
                    leax      stmts,u
                    aslb
                    abx
                    sty       ,x
                    inc       <nst
                    lda       <stpre
                    beq       sa0
                    sta       ,y+
                    clr       <stpre
sa0                 ldx       2,s
                    ldb       ,s
                    beq       sa2
sa1                 lda       ,x+
                    sta       ,y+
                    decb
                    bne       sa1
sa2                 clr       ,y+
                    sty       <bnext
                    andcc     #^Carry
                    puls      d,x,y,pc
sa.full             inc       <bfull
                    clr       <stpre
                    orcc      #Carry
                    puls      d,x,y,pc

blkbegin            clr       <nst
                    clr       <casep
                    clr       <bdepth
                    clr       <bfull
                    leax      blkbuf,u
                    stx       <bnext
                    rts

stmt                pshs      a
                    leax      stmts,u
                    ldb       ,s
                    aslb
                    abx
                    ldx       ,x
                    ldb       #K.PAT
                    lda       ,x
                    cmpa      #'(
                    beq       sm1
                    ldb       #K.DSEMI
                    cmpa      #';
                    beq       sm1
                    ldb       #K.FUNC
                    cmpa      #1
                    beq       sm1
                    lbsr      keyword
                    tfr       a,b
                    puls      a,pc
sm1                 leay      1,x
                    puls      a,pc

blkend              pshs      b,x,y
                    clr       ,-s
be1                 inca
                    cmpa      <nst
                    bhs       be.no
                    bsr       stmt
                    cmpb      #K.IF
                    beq       be.in
                    cmpb      #K.WHILE
                    beq       be.in
                    cmpb      #K.UNTIL
                    beq       be.in
                    cmpb      #K.FOR
                    beq       be.in
                    cmpb      #K.CASE
                    beq       be.in
                    cmpb      #K.FUNC
                    beq       be.in
                    cmpb      #K.FI
                    beq       be.out
                    cmpb      #K.ESAC
                    beq       be.out
                    cmpb      #K.RBRACE
                    beq       be.out
                    cmpb      #K.DONE
                    bne       be1
be.out              tst       ,s
                    beq       be.yes
                    dec       ,s
                    bra       be1
be.in               inc       ,s
                    bra       be1
be.yes              leas      1,s
                    andcc     #^Carry
                    puls      b,x,y,pc
be.no               leas      1,s
                    orcc      #Carry
                    puls      b,x,y,pc

blknext             pshs      b,x,y
bn1                 inca
                    cmpa      ,s
                    bhs       bn9
                    pshs      a
                    lbsr      stmt
                    puls      a
                    cmpb      #K.THEN
                    beq       bn9
                    cmpb      #K.ELIF
                    beq       bn9
                    cmpb      #K.ELSE
                    beq       bn9
                    cmpb      #K.DO
                    beq       bn9
                    cmpb      #K.IF
                    beq       bn2
                    cmpb      #K.WHILE
                    beq       bn2
                    cmpb      #K.UNTIL
                    beq       bn2
                    cmpb      #K.FOR
                    beq       bn2
                    cmpb      #K.FUNC
                    beq       bn2
                    cmpb      #K.CASE
                    bne       bn1
bn2                 bsr       blkend
                    bcc       bn1
                    lda       ,s
bn9                 puls      b,x,y,pc

runblk              pshs      d
rb1                 lda       ,s
                    cmpa      1,s
                    lbhs      rb9
                    tst       <quit
                    lbne      rb9
                    tst       <brk
                    lbne      rb9
                    tst       <cont
                    lbne      rb9
                    tst       <ret
                    lbne      rb9
                    lbsr      stmt
                    cmpb      #K.IF
                    lbeq      rb.if
                    cmpb      #K.WHILE
                    lbeq      rb.wh
                    cmpb      #K.UNTIL
                    lbeq      rb.wh
                    cmpb      #K.FOR
                    lbeq      rb.for
                    cmpb      #K.CASE
                    lbeq      rb.case
                    cmpb      #K.FUNC
                    lbeq      rb.fdef
                    cmpb      #K.LBRACE
                    beq       rb.nop
                    cmpb      #K.RBRACE
                    beq       rb.nop
                    cmpb      #K.BREAK
                    bne       rb2
                    inc       <brk
                    bra       rb9
rb2                 cmpb      #K.CONT
                    bne       rb3
                    inc       <cont
                    bra       rb9
rb3                 lbsr      runtext
rb.nop              inc       ,s
                    bra       rb1
rb9                 puls      d,pc

rb.if               lda       ,s
                    lbsr      blkend
                    lbcs      rb.bad
                    pshs      a
                    lda       1,s
ri1                 pshs      a
                    lbsr      stmt
                    leax      ,y
                    lbsr      runtext
                    puls      a
                    ldb       ,s
                    lbsr      blknext
                    pshs      a
                    lbsr      stmt
                    puls      a
                    cmpb      #K.THEN
                    lbne      rb.bad1
                    pshs      a
                    ldb       1,s
                    lbsr      blknext
                    tfr       a,b
                    puls      a
                    tst       <status
                    bne       ri2
                    inca
                    lbsr      runblk
                    bra       ri9
ri2                 tfr       b,a
                    cmpa      ,s
                    beq       ri8
                    pshs      a
                    lbsr      stmt
                    puls      a
                    cmpb      #K.ELIF
                    beq       ri1
                    inca
                    ldb       ,s
                    lbsr      runblk
                    bra       ri9
ri8                 clr       <status
ri9                 puls      a
                    inca
                    sta       ,s
                    lbra      rb1

rb.wh               lda       ,s
                    lbsr      blkend
                    lbcs      rb.bad
                    pshs      a
                    lda       1,s
                    ldb       ,s
                    lbsr      blknext
                    pshs      a
                    lbsr      stmt
                    puls      a
                    cmpb      #K.DO
                    lbne      rb.bad1
                    pshs      a
rw1                 tst       <quit
                    bne       rw8
                    lda       2,s
                    lbsr      stmt
                    pshs      b
                    leax      ,y
                    lbsr      runtext
                    puls      b
                    lda       <status
                    cmpb      #K.UNTIL
                    bne       rw2
                    tsta
                    beq       rw8
                    bra       rw3
rw2                 tsta
                    bne       rw8
rw3                 lda       ,s
                    inca
                    ldb       1,s
                    lbsr      runblk
                    clr       <cont
                    tst       <ret
                    bne       rw8
                    tst       <brk
                    beq       rw1
rw8                 clr       <brk
                    clr       <status
                    leas      1,s
                    puls      a
                    inca
                    sta       ,s
                    lbra      rb1

rb.for              lda       ,s
                    lbsr      blkend
                    lbcs      rb.bad
                    pshs      a
                    lda       1,s
                    ldb       ,s
                    lbsr      blknext
                    pshs      a
                    lbsr      stmt
                    puls      a
                    cmpb      #K.DO
                    lbne      rb.bad1
                    pshs      a
                    lda       2,s
                    lbsr      stmt
                    leax      ,y
                    lbsr      forwords
                    bcs       rf.bad
                    pshs      x
                    leay      ,x
rf0                 tst       ,y+
                    bne       rf0
                    pshs      y
rf1                 ldy       ,s
                    tst       ,y+
                    beq       rf8
                    ldx       2,s
                    lbsr      forset
                    sty       ,s
                    lda       4,s
                    inca
                    ldb       5,s
                    lbsr      runblk
                    clr       <cont
                    tst       <quit
                    bne       rf8
                    tst       <ret
                    bne       rf8
                    tst       <brk
                    beq       rf1
rf8                 clr       <brk
                    leas      2,s
                    puls      x
                    stx       <forp
                    leas      1,s
                    puls      a
                    inca
                    sta       ,s
                    lbra      rb1
rf.bad              leas      1,s
rb.bad1             leas      1,s
rb.bad              leax      blkerr,pcr
                    lbsr      eb.start
                    lbsr      eb.str
                    lbsr      eb.end
                    lda       #2
                    sta       <status
                    puls      d,pc
blkerr              fcn       "bad block"

rb.case             lda       ,s
                    lbsr      blkend
                    lbcs      rb.bad
                    pshs      a
                    lda       1,s
                    lbsr      stmt
                    leax      ,y
                    lbsr      caseword
                    lbcs      rb.bad1
                    pshs      x
                    clr       <status
                    lda       3,s
rk1                 inca
                    cmpa      2,s
                    bhs       rk8
                    pshs      a
                    lbsr      stmt
                    puls      a
                    cmpb      #K.PAT
                    beq       rk2
                    lbsr      blkskip
                    bra       rk1
rk2                 ldx       ,s
                    lbsr      casepat
                    bne       rk1
                    pshs      a
                    ldb       3,s
                    lbsr      clend
                    tfr       a,b
                    puls      a
                    inca
                    lbsr      runblk
rk8                 puls      x
                    stx       <forp
                    puls      a
                    inca
                    sta       ,s
                    lbra      rb1

blkskip             cmpb      #K.IF
                    beq       bk1
                    cmpb      #K.WHILE
                    beq       bk1
                    cmpb      #K.UNTIL
                    beq       bk1
                    cmpb      #K.FOR
                    beq       bk1
                    cmpb      #K.FUNC
                    beq       bk1
                    cmpb      #K.CASE
                    bne       bk9
bk1                 pshs      a
                    lbsr      blkend
                    bcc       bk2
                    lda       ,s
bk2                 leas      1,s
bk9                 rts

clend               pshs      b
cl1                 inca
                    cmpa      ,s
                    bhs       cl9
                    pshs      a
                    lbsr      stmt
                    puls      a
                    cmpb      #K.PAT
                    beq       cl9
                    cmpb      #K.DSEMI
                    beq       cl9
                    bsr       blkskip
                    bra       cl1
cl9                 puls      b,pc

caseword            pshs      y
                    lbsr      lex
                    bcs       cw.bad
                    leax      tokbuf,u
                    clrb
cw1                 lda       ,x+
                    beq       cw2
                    cmpa      #T.WORD
                    bne       cw1
                    incb
cw1a                tst       ,x+
                    bne       cw1a
                    bra       cw1
cw2                 ldy       <forp
                    pshs      y
                    cmpb      #2
                    blo       cw4
                    leax      tokbuf,u
cw3                 lda       ,x+
                    cmpa      #T.WORD
                    bne       cw3
                    leay      forbuf+FORSZ-1,u
                    pshs      y
                    ldy       2,s
cw3a                cmpy      ,s
                    bhs       cw.bad2
                    lda       ,x+
                    sta       ,y+
                    bne       cw3a
                    leas      2,s
                    bra       cw5
cw4                 clr       ,y+
cw5                 sty       <forp
                    puls      x
                    andcc     #^Carry
                    puls      y,pc
cw.bad2             leas      4,s
cw.bad              orcc      #Carry
                    puls      y,pc

casepat             pshs      a,x,y
cp1                 leay      tmpbuf,u
                    ldx       3,s
                    clrb
cp2                 lda       ,x+
                    beq       cp5
                    tstb
                    bne       cp3
                    cmpa      #'|
                    beq       cp5
                    cmpa      #''
                    beq       cp2q
                    cmpa      #'"
                    beq       cp2q
                    cmpa      #'\
                    bne       cp4
                    lda       ,x+
                    bne       cp4
                    leax      -1,x
                    bra       cp5
cp2q                tfr       a,b
                    bra       cp2
cp3                 pshs      b
                    cmpa      ,s+
                    bne       cp4
                    clrb
                    bra       cp2
cp4                 tstb
                    bne       cp4a
                    cmpa      #C$SPAC
                    beq       cp2
                    cmpa      #9
                    beq       cp2
cp4a                pshs      x
                    leax      tmpbuf+PATHMAX-1,u
                    pshs      x
                    cmpy      ,s++
                    puls      x
                    bhs       cp2
                    sta       ,y+
                    bra       cp2
cp5                 clr       ,y
                    stx       3,s
                    ldx       1,s
                    leay      tmpbuf,u
                    inc       <mexact
                    lbsr      match
                    pshs      cc
                    clr       <mexact
                    puls      cc
                    beq       cp9
                    ldx       3,s
                    lda       -1,x
                    bne       cp1
                    lda       #1
cp9                 puls      a,x,y,pc

ccase               pshs      y
                    leay      ,x
cc1                 lda       ,y
                    lbsr      lineend
                    beq       cc8
                    cmpa      #C$SPAC
                    beq       cc2
                    cmpa      #9
                    bne       cc3
cc2                 ldd       1,y
                    cmpd      #"in
                    bne       cc3
                    lda       3,y
                    lbsr      lineend
                    beq       cc4
                    cmpa      #C$SPAC
                    beq       cc4
                    cmpa      #9
                    beq       cc4
                    cmpa      #';
                    beq       cc4
cc3                 leay      1,y
                    bra       cc1
cc4                 leay      3,y
cc8                 tfr       y,d
                    pshs      x
                    subd      ,s++
                    tfr       b,a
                    lbsr      stadd
                    inc       <bdepth
                    inc       <casep
                    leax      ,y
                    lda       ,x
                    cmpa      #';
                    bne       cc9
                    ldb       1,x
                    cmpb      #';
                    beq       cc9
                    leax      1,x
cc9                 puls      y,pc

cpat                pshs      y
                    lda       ,x
                    cmpa      #'(
                    bne       cpt1
                    leax      1,x
cpt1                leay      ,x
                    clrb
cpt2                lda       ,y
                    lbsr      lineend
                    beq       cpt5
                    tstb
                    bne       cpt3
                    cmpa      #')
                    beq       cpt5
                    cmpa      #''
                    beq       cpt2q
                    cmpa      #'"
                    beq       cpt2q
                    cmpa      #'\
                    bne       cpt4
                    leay      1,y
                    lda       ,y
                    lbsr      lineend
                    beq       cpt5
                    bra       cpt4
cpt2q               tfr       a,b
                    bra       cpt4
cpt3                pshs      b
                    cmpa      ,s+
                    bne       cpt4
                    clrb
cpt4                leay      1,y
                    bra       cpt2
cpt5                lda       #'(
                    sta       <stpre
                    tfr       y,d
                    pshs      x
                    subd      ,s++
                    tfr       b,a
                    lbsr      stadd
                    clr       <casep
                    leax      ,y
                    lda       ,x
                    cmpa      #')
                    bne       cpt9
                    leax      1,x
cpt9                puls      y,pc

runtext             pshs      d,x,y
                    lbsr      runlx
                    puls      d,x,y,pc

isfdef              pshs      a,x
if0                 lda       ,x
                    cmpa      #C$SPAC
                    beq       if0a
                    cmpa      #9
                    bne       if0b
if0a                leax      1,x
                    bra       if0
if0b                lda       ,x
                    lbsr      isalpha
                    bcs       if.no
                    lbsr      namelen
                    leay      b,x
if1                 lda       ,y+
                    cmpa      #C$SPAC
                    beq       if1
                    cmpa      #'(
                    bne       if.no
if2                 lda       ,y+
                    cmpa      #C$SPAC
                    beq       if2
                    cmpa      #')
                    bne       if.no
                    lda       #1
                    puls      a,x,pc
if.no               clra
                    puls      a,x,pc

fnext               pshs      b
fn1                 tst       ,y+
                    bne       fn1
                    ldb       ,y+
                    beq       fn9
fn2                 tst       ,y+
                    bne       fn2
                    decb
                    bne       fn2
fn9                 puls      b,pc

ffind               leay      funcbuf,u
ff1                 tst       ,y
                    beq       ff.no
                    lbsr      streq
                    beq       ff9
                    bsr       fnext
                    bra       ff1
ff9                 andcc     #^Carry
                    rts
ff.no               orcc      #Carry
                    rts

rb.fdef             lda       ,s
                    lbsr      blkend
                    lbcs      rb.bad
                    pshs      a
                    lda       1,s
                    lbsr      stmt
                    leax      ,y
                    bsr       ffind
                    bcs       fd2
                    pshs      x,y
                    bsr       fnext
                    pshs      y
fd0                 tst       ,y
                    beq       fd0a
                    bsr       fnext
                    bra       fd0
fd0a                tfr       y,d
                    subd      ,s
                    addd      #1
                    puls      y
                    ldx       2,s
fd1                 pshs      d
                    lda       ,y+
                    sta       ,x+
                    puls      d
                    subd      #1
                    bne       fd1
                    puls      x,y
                    bsr       ffind
fd2                 pshs      y
                    lbsr      fput
                    bcc       fd3
                    ldy       ,s
                    ldb       #E$MemFul
                    ldx       #0
                    lbsr      perr
                    lda       #2
                    sta       <status
fd3                 clr       ,y
                    leas      2,s
                    puls      a
                    inca
                    sta       ,s
                    lbra      rb1

fput                pshs      x
                    leax      funcbuf+FUNCSZ-2,u
                    pshs      x
                    ldx       2,s
fp1                 cmpy      ,s
                    bhs       fp.fuln
                    lda       ,x+
                    sta       ,y+
                    bne       fp1
                    pshs      y
                    clr       ,y+
                    lda       11,s
fp2                 inca
                    cmpa      10,s
                    bhs       fp9
                    pshs      a
                    pshs      y
                    lbsr      stmt
                    puls      y
                    cmpb      #K.LBRACE
                    beq       fp4
fp3                 cmpy      3,s
                    bhs       fp.full1
                    lda       ,x+
                    sta       ,y+
                    bne       fp3
                    inc       [1,s]
fp4                 puls      a
                    bra       fp2
fp9                 leas      4,s
                    andcc     #^Carry
                    puls      x,pc
fp.full1            leas      1,s
                    leas      2,s
fp.fuln             leas      2,s
                    orcc      #Carry
                    puls      x,pc

fcall               ldx       cmdv,u
                    lbsr      ffind
                    bcc       fq0
                    rts
fq0                 pshs      y
                    ldd       <posv
                    pshs      d
                    lda       <posc
                    ldb       <nst
                    pshs      d
                    ldd       <bnext
                    pshs      d
                    ldd       <tokp
                    pshs      d
                    lda       <lexmore
                    ldb       <prevp
                    pshs      d
                    lda       <curp
                    ldb       <bg
                    pshs      d
                    lda       <lastpid
                    ldb       <npl
                    pshs      d
                    ldd       <sv0
                    pshs      d
                    lda       <sv0+2
                    pshs      a
                    ldx       #MAXPL
                    leay      plpid,u
fq1                 lda       ,y+
                    pshs      a
                    leax      -1,x
                    bne       fq1
                    lda       #$FF
                    sta       <sv0
                    sta       <sv0+1
                    sta       <sv0+2
                    ldx       <tokp
                    ldy       <bnext
fq2                 lbsr      fq.room
                    bcs       fq.fult
                    lda       ,x+
                    sta       ,y+
                    beq       fq3a
                    cmpa      #T.WORD
                    bne       fq2
fq3                 lbsr      fq.room
                    bcs       fq.fult
                    lda       ,x+
                    sta       ,y+
                    bne       fq3
                    bra       fq2
fq3a                sty       <bnext
                    leax      cmdv+2,u
                    clrb
fq4                 ldx       ,x
                    beq       fq6
                    incb
fq5                 lbsr      fq.room
                    bcs       fq.full
                    lda       ,x+
                    sta       ,y+
                    bne       fq5
                    pshs      b
                    leax      cmdv,u
                    aslb
                    abx
                    puls      b
                    leax      2,x
                    bra       fq4
fq6                 stb       <posc
                    ldx       <bnext
                    sty       <posv
fq7                 tstb
                    beq       fq8
                    lbsr      fq.room2
                    bcs       fq.full
                    stx       ,y++
fq7a                tst       ,x+
                    bne       fq7a
                    decb
                    bra       fq7
fq8                 lbsr      fq.room2
                    bcs       fq.full
                    clr       ,y+
                    clr       ,y+
                    sty       <bnext
                    ldx       MAXPL+17,s
fq9                 tst       ,x+
                    bne       fq9
                    ldb       ,x+
                    beq       fq11
fq10                lda       <nst
                    cmpa      #MAXST
                    bhs       fq.full
                    pshs      b,x
                    ldb       <nst
                    clra
                    aslb
                    rola
                    leay      stmts,u
                    leay      d,y
                    puls      b,x
                    stx       ,y
                    inc       <nst
fq10a               tst       ,x+
                    bne       fq10a
                    decb
                    bne       fq10
fq11                lda       MAXPL+14,s
                    ldb       <nst
                    clr       <status
                    lbsr      runblk
                    bra       fq.end
fq.fult             bsr       fq.err
                    bra       fq14
fq.full             bsr       fq.err
fq.end              clr       <ret
                    clr       <brk
                    clr       <cont
                    ldx       MAXPL+11,s
                    ldy       MAXPL+9,s
fq12                lda       ,x+
                    sta       ,y+
                    beq       fq14
                    cmpa      #T.WORD
                    bne       fq12
fq13                lda       ,x+
                    sta       ,y+
                    bne       fq13
                    bra       fq12
fq14                ldx       #MAXPL
                    leay      plpid+MAXPL,u
fq15                puls      a
                    sta       ,-y
                    leax      -1,x
                    bne       fq15
                    puls      a
                    sta       <sv0+2
                    puls      d
                    std       <sv0
                    puls      d
                    sta       <lastpid
                    stb       <npl
                    puls      d
                    sta       <curp
                    stb       <bg
                    puls      d
                    sta       <lexmore
                    stb       <prevp
                    puls      d
                    std       <tokp
                    puls      d
                    std       <bnext
                    puls      d
                    sta       <posc
                    stb       <nst
                    puls      d
                    std       <posv
                    puls      y
                    andcc     #^Carry
                    rts
fq.err              ldb       #E$MemFul
                    ldx       cmdv,u
                    lbsr      perr
                    lda       #2
                    sta       <status
                    rts
fq.room2            pshs      y
                    leay      1,y
                    bsr       fq.room
                    puls      y,pc
fq.room             pshs      x
                    leax      blkbuf+BLKSZ,u
                    pshs      x
                    cmpy      ,s++
                    puls      x
                    bhs       fqr.no
                    andcc     #^Carry
                    rts
fqr.no              orcc      #Carry
                    rts

forwords            pshs      y
fw0                 lda       ,x
                    cmpa      #C$SPAC
                    beq       fw0a
                    cmpa      #9
                    bne       fw0b
fw0a                leax      1,x
                    bra       fw0
fw0b                lda       ,x
                    lbsr      isalpha
                    bcs       fw.bad
                    ldy       <forp
                    pshs      y
fw1                 lda       ,x
                    lbsr      isnamec
                    bcs       fw2
                    sta       ,y+
                    leax      1,x
                    bra       fw1
fw2                 clr       ,y+
fw3                 lda       ,x
                    cmpa      #C$SPAC
                    beq       fw3b
                    cmpa      #9
                    bne       fw3a
fw3b                leax      1,x
                    bra       fw3
fw3a                ldd       ,x
                    cmpd      #"in
                    bne       fw.pos
                    lda       2,x
                    beq       fw4
                    cmpa      #C$SPAC
                    beq       fw4
                    cmpa      #9
                    beq       fw4
                    cmpa      #C$CR
                    beq       fw4
                    cmpa      #C$LF
                    bne       fw.pos
fw4                 leax      2,x
                    pshs      y
                    lbsr      lex
                    puls      y
                    bcs       fw.bad1
                    leax      tokbuf,u
fw5                 lda       ,x+
                    beq       fw8
                    cmpa      #T.WORD
                    bne       fw5
                    lda       #1
                    sta       ,y+
fw6                 pshs      y
                    leay      forbuf+FORSZ-3,u
                    cmpy      ,s
                    puls      y
                    bls       fw.bad1
                    lda       ,x+
                    sta       ,y+
                    bne       fw6
                    bra       fw5
fw.pos              ldx       <posv
                    ldb       <posc
                    beq       fw8
fw7                 pshs      x
                    ldx       ,x
                    lda       #1
                    sta       ,y+
fw7a                lda       ,x+
                    sta       ,y+
                    bne       fw7a
                    puls      x
                    leax      2,x
                    decb
                    bne       fw7
fw8                 clr       ,y+
                    sty       <forp
                    puls      x
                    andcc     #^Carry
                    puls      y,pc
fw.bad1             leas      2,s
fw.bad              orcc      #Carry
                    puls      y,pc

forset              pshs      x,y
                    leay      parbuf,u
fs1                 lda       ,x+
                    sta       ,y+
                    bne       fs1
                    lda       #'=
                    sta       -1,y
                    ldx       2,s
fs2                 lda       ,x+
                    sta       ,y+
                    bne       fs2
                    stx       2,s
                    leax      parbuf,u
                    clra
                    lbsr      varset
                    puls      x,y,pc
