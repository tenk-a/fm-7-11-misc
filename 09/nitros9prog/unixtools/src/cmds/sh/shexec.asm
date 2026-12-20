* shexec.asm: run the tokens

exec                leax      tokbuf,u
                    stx       <tokp
                    lda       ,x
                    beq       ex9
                    lbra      pipeline
ex9                 rts

findterm            leax      tokbuf,u
                    stx       <tokp
                    bra       skippl

skippl              ldx       <tokp
sk1                 lda       ,x
                    bsr       isterm
                    beq       sk9
                    leax      1,x
                    cmpa      #T.WORD
                    bne       sk1
sk2                 tst       ,x+
                    bne       sk2
                    bra       sk1
sk9                 stx       <tokp
                    rts

isterm              tsta
                    beq       ist9
                    cmpa      #T.SEMI
                    beq       ist9
                    cmpa      #T.AMP
                    beq       ist9
                    cmpa      #T.AND
                    beq       ist9
                    cmpa      #T.OR
ist9                rts

pipeline            ldx       <tokp
                    pshs      x
                    bsr       skippl
                    clr       <bg
                    cmpa      #T.AMP
                    bne       pl0
                    inc       <bg
pl0                 puls      x
                    stx       <tokp
                    clr       <lastpid
                    clr       <npl
                    lda       #$FF
                    sta       <prevp
pl1                 lbsr      parsecmd
                    bcs       pl.serr
                    lda       #$FF
                    sta       <curp
                    ldx       <tokp
                    lda       ,x
                    cmpa      #T.PIPE
                    bne       pl2
                    leax      pipen,pcr
                    lda       #UPDAT.
                    os9       I$Open
                    bcs       pl.perr
                    sta       <curp
pl2                 lbsr      runcmd
                    lda       <prevp
                    cmpa      #$FF
                    beq       pl3
                    os9       I$Close
pl3                 lda       <curp
                    sta       <prevp
                    ldx       <tokp
                    lda       ,x
                    cmpa      #T.PIPE
                    bne       pl4
                    leax      1,x
                    stx       <tokp
                    bra       pl1
pl4                 tst       <bg
                    bne       pl.bg
                    lbsr      waitfg
                    bra       pl9
pl.bg               lda       <lastpid
                    beq       pl9
                    sta       <lastbg
                    lbsr      showpid
                    clr       <status
pl9                 ldx       <tokp
                    lda       ,x
                    rts
pl.perr             ldx       #0
                    lbsr      perr
                    bra       pl.e
pl.serr             tstb
                    beq       pl.serr1
                    ldx       #0
                    lbsr      perr
                    bra       pl.e
pl.serr1            leax      synerr,pcr
                    lbsr      eb.start
                    lbsr      eb.str
                    lbsr      eb.end
pl.e                lda       #2
                    sta       <status
                    lda       <prevp
                    cmpa      #$FF
                    beq       pl.e1
                    os9       I$Close
pl.e1               lbsr      skippl
                    bra       pl9
pipen               fcn       "/pipe"
synerr              fcn       "syntax error"

showpid             lbsr      flush
                    leax      tmpbuf,u
                    lda       #'[
                    sta       ,x+
                    pshs      x
                    ldb       <lastpid
                    clra
                    lbsr      utoa
                    puls      y
shp1                lda       ,x+
                    sta       ,y+
                    bne       shp1
                    lda       #']
                    sta       -1,y
                    leay      1,y
                    leax      tmpbuf,u
                    pshs      x
                    tfr       y,d
                    subd      ,s++
                    tfr       d,y
                    lda       #STDERR
                    lbra      wreol

waitfg              tst       <npl
                    beq       wf9
wf1                 os9       F$Wait
                    bcc       wf2
                    cmpb      #E$NoChld
                    beq       wf9
                    bra       wf1
wf2                 cmpa      <lastpid
                    bne       wf3
                    stb       <status
                    pshs      a
                    leax      plpid,u
                    ldb       <npl
wf2a                lda       ,x+
                    beq       wf2b
                    cmpa      ,s
                    beq       wf2b
                    pshs      b
                    ldb       #S$Kill
                    os9       F$Send
                    puls      b
wf2b                decb
                    bne       wf2a
                    puls      a
wf3                 leax      plpid,u
                    ldb       <npl
wf4                 cmpa      ,x+
                    beq       wf5
                    decb
                    bne       wf4
                    bra       wf1
wf5                 clr       -1,x
                    ldb       <npl
                    leax      plpid,u
wf6                 tst       ,x+
                    bne       wf1
                    decb
                    bne       wf6
wf9                 clr       <npl
                    rts

parsecmd            clr       <ncmd
                    clr       <nrd
                    leay      cmdv,u
                    ldx       <tokp
pc1                 lda       ,x
                    bsr       isterm
                    beq       pc9
                    cmpa      #T.PIPE
                    beq       pc9
                    cmpa      #T.WORD
                    bne       pc3
                    leax      1,x
                    ldb       <ncmd
                    cmpb      #MAXW
                    bhs       pc.many
                    stx       ,y++
                    inc       <ncmd
pc2                 tst       ,x+
                    bne       pc2
                    bra       pc1
pc3                 leax      1,x
                    pshs      y
                    ldb       <nrd
                    cmpb      #MAXRD
                    bhs       pc.serr
                    leay      rdtab,u
                    pshs      b
                    aslb
                    addb      ,s+
                    leay      b,y
                    sta       ,y
                    cmpa      #T.ERR2O
                    beq       pc4
                    cmpa      #T.O2ERR
                    beq       pc4
                    lda       ,x
                    cmpa      #T.WORD
                    bne       pc.serr
                    leax      1,x
                    stx       1,y
pc3a                tst       ,x+
                    bne       pc3a
pc4                 inc       <nrd
                    puls      y
                    bra       pc1
pc9                 clr       ,y
                    clr       1,y
                    stx       <tokp
                    andcc     #^Carry
                    rts
pc.serr             puls      y
                    clrb
pc.err              stx       <tokp
                    orcc      #Carry
                    rts
pc.many             ldb       #E$IllArg
                    bra       pc.err

runcmd              tst       <ncmd
                    bne       rc1
                    lbsr      setio
                    lbra      resio
rc1                 ldx       cmdv,u
                    lbsr      namelen
                    tstb
                    beq       rc2
                    lda       b,x
                    cmpa      #'=
                    bne       rc2
                    lda       <ncmd
                    cmpa      #1
                    bne       rc2
                    clra
                    lbsr      varset
                    bcs       rc.err0
                    clr       <status
                    rts
rc2                 ldx       cmdv,u
                    ldd       ,x
                    cmpd      #'[*256
                    bne       rc2a
                    ldb       <ncmd
                    decb
                    beq       rc2.e
                    leay      cmdv,u
                    aslb
                    ldx       b,y
                    ldd       ,x
                    cmpd      #']*256
                    bne       rc2.e
                    ldb       <ncmd
                    decb
                    stb       <ncmd
                    aslb
                    clr       b,y
                    incb
                    clr       b,y
                    leax      testnm,pcr
                    stx       cmdv,u
rc2a                lbsr      setio
                    bcs       rc9
                    lbsr      fcall
                    bcc       rc8
                    lbsr      builtin
                    bcc       rc8
                    lbsr      mkparam
                    bcs       rc.err
                    lbsr      forkcmd
                    lbsr      resio
rc9                 rts
rc8                 lbra      resio
rc2.e               ldb       #E$IllArg
                    bra       rc.err0
rc.err              lbsr      resio
rc.err0             ldx       cmdv,u
                    lbsr      perr
                    lda       #1
                    sta       <status
                    rts

setio               lda       <prevp
                    cmpa      #$FF
                    beq       si1
                    clrb
                    lbsr      redir
                    os9       I$Close
                    lda       #$FF
                    sta       <prevp
si1                 lda       <curp
                    cmpa      #$FF
                    beq       si2
                    ldb       #STDOUT
                    lbsr      redir
si2                 leay      rdtab,u
                    ldb       <nrd
                    beq       si9
si3                 pshs      b,y
                    lda       ,y
                    ldx       1,y
                    lbsr      openrd
                    bcs       si.err
                    lbsr      redir
                    os9       I$Close
                    puls      b,y
                    leay      3,y
                    decb
                    bne       si3
si9                 andcc     #^Carry
                    rts
si.err              lbsr      perr
                    lda       #1
                    sta       <status
                    puls      b,y
                    lbsr      resio
                    orcc      #Carry
                    rts

openrd              cmpa      #T.ERR2O
                    bne       or1
                    lda       #STDOUT
                    os9       I$Dup
                    ldb       #STDERR
                    rts
or1                 cmpa      #T.O2ERR
                    bne       or2
                    lda       #STDERR
                    os9       I$Dup
                    ldb       #STDOUT
                    rts
or2                 pshs      a,x
                    leay      pathbuf,u
                    lbsr      fixpath
                    lda       ,s
                    cmpa      #T.LT
                    bne       or3
                    lda       #READ.
                    os9       I$Open
                    ldb       #STDIN
                    bra       or9
or3                 cmpa      #T.GTGT
                    beq       or.app
                    cmpa      #T.ERRAPP
                    beq       or.app
                    pshs      x
                    lda       #WRITE.
                    ldb       #READ.+WRITE.+PREAD.
                    os9       I$Create
                    puls      x
                    bcc       or.fd
                    cmpb      #E$CEF
                    bne       or.e
                    lda       #WRITE.
                    os9       I$Open
                    bcs       or.e
                    pshs      a,u
                    ldb       #SS.Size
                    ldx       #0
                    ldu       #0
                    os9       I$SetStt
                    puls      a,u
                    bcs       or.e
                    bra       or.fd
or.app              pshs      x
                    lda       #WRITE.
                    os9       I$Open
                    puls      x
                    bcc       or.a1
                    cmpb      #E$PNNF
                    bne       or.e
                    lda       #WRITE.
                    ldb       #READ.+WRITE.+PREAD.
                    os9       I$Create
                    bcs       or.e
                    bra       or.fd
or.a1               pshs      a,u
                    ldb       #SS.Size
                    os9       I$GetStt
                    bcs       or.a2
                    lda       ,s
                    os9       I$Seek
or.a2               puls      a,u
                    bcs       or.e
or.fd               ldb       ,s
                    cmpb      #T.ERR
                    blo       or.fd1
                    ldb       #STDERR
                    bra       or.ok
or.fd1              ldb       #STDOUT
                    bra       or.ok
or9                 bcs       or.e
or.ok               leas      3,s
                    andcc     #^Carry
                    rts
or.e                ldx       1,s
                    leas      3,s
                    orcc      #Carry
                    rts

redir               pshs      d,x
                    clr       <outt
                    leax      sv0,u
                    lda       b,x
                    cmpa      #$FF
                    bne       rdr1
                    tfr       b,a
                    os9       I$Dup
                    bcs       rdr9
                    ldb       1,s
                    sta       b,x
rdr1                lda       1,s
                    os9       I$Close
                    lda       ,s
                    os9       I$Dup
rdr9                puls      d,x,pc

resio               pshs      d,x
                    clr       <outt
                    ldb       #2
rs1                 leax      sv0,u
                    lda       b,x
                    cmpa      #$FF
                    beq       rs2
                    pshs      b
                    tfr       b,a
                    os9       I$Close
                    ldb       ,s
                    lda       b,x
                    os9       I$Dup
                    ldb       ,s
                    lda       b,x
                    os9       I$Close
                    puls      b
                    lda       #$FF
                    sta       b,x
rs2                 decb
                    bpl       rs1
                    puls      d,x,pc

mkparam             leay      parbuf,u
                    leax      cmdv+2,u
                    pshs      x
mp1                 ldx       [,s]
                    beq       mp8
                    pshs      y
                    leay      parbuf+PARSZ-80,u
                    cmpy      ,s
                    puls      y
                    bls       mp.full
                    pshs      y
                    leay      parbuf,u
                    cmpy      ,s
                    puls      y
                    beq       mp2
                    lda       #C$SPAC
                    sta       ,y+
mp2                 bsr       putarg
                    puls      x
                    leax      2,x
                    pshs      x
                    bra       mp1
mp8                 leas      2,s
                    lda       #C$CR
                    sta       ,y+
                    leax      parbuf+PARSZ,u
                    lda       #1
                    lbsr      varenv
                    bcs       mp.full1
                    tfr       y,d
                    pshs      d
                    leax      parbuf,u
                    tfr       x,d
                    pshs      d
                    ldd       2,s
                    subd      ,s++
                    std       <parlen
                    leas      2,s
                    andcc     #^Carry
                    rts
mp.full             leas      2,s
mp.full1            ldb       #E$MemFul
                    orcc      #Carry
                    rts

putarg              bsr       needq
                    bcc       pa.pl
                    lda       #'"
                    sta       ,y+
pa1                 bsr       pafull
                    bhs       pa2
                    lda       ,x+
                    beq       pa2
                    cmpa      #'"
                    beq       pa.e
                    cmpa      #'\
                    beq       pa.e
                    cmpa      #'$
                    bne       pa.s
pa.e                ldb       #'\
                    stb       ,y+
pa.s                sta       ,y+
                    bra       pa1
pa2                 lda       #'"
                    sta       ,y+
                    rts
pa.pl               bsr       pafull
                    bhs       pa9
                    lda       ,x+
                    beq       pa9
                    sta       ,y+
                    bra       pa.pl
pa9                 rts
pafull              pshs      x
                    leax      parbuf+PARSZ-80,u
                    pshs      x
                    cmpy      ,s++
                    puls      x,pc

needq               pshs      x
                    tst       ,x
                    beq       nq.y
nq1                 lda       ,x+
                    beq       nq.n
                    pshs      x
                    leax      nqchars,pcr
nq2                 ldb       ,x+
                    beq       nq3
                    pshs      b
                    cmpa      ,s+
                    bne       nq2
                    puls      x
                    bra       nq.y
nq3                 puls      x
                    bra       nq1
nq.n                andcc     #^Carry
                    puls      x,pc
nq.y                orcc      #Carry
                    puls      x,pc
nqchars             fcb       C$SPAC,9
                    fcc       /'"\$|&;<>#/
                    fcb       0

forkcmd             ldx       cmdv,u
                    pshs      x
fc1                 lda       ,x+
                    beq       fc.path
                    cmpa      #'/
                    bne       fc1
                    ldx       ,s
                    lda       ,x
                    cmpa      #'/
                    beq       fc1b
                    pshs      x
                    leax      pwdnm,pcr
                    ldb       #3
                    lbsr      varget
                    bcs       fc1a
                    leay      tmpbuf,u
                    lbsr      strcpy
                    lbsr      strlen
                    leay      d,y
                    lda       #'/
                    sta       ,y+
                    ldx       ,s
                    lbsr      strcpy
                    leax      tmpbuf,u
                    stx       ,s
fc1a                puls      x
fc1b                leay      pathbuf,u
                    lbsr      fixpath
                    leay      cmdpath,u
                    lbsr      strcpy
                    lbsr      tryfork
                    bra       fc.done
fc.path             leax      pathnm,pcr
                    ldb       #4
                    lbsr      varget
                    bcc       fc2
                    leax      defpath,pcr
fc2                 leay      tmpbuf,u
fc3                 lda       ,x
                    beq       fc4
                    cmpa      #':
                    beq       fc4
                    sta       ,y+
                    leax      1,x
                    pshs      y
                    leay      tmpbuf+PATHMAX-32,u
                    cmpy      ,s
                    puls      y
                    bhi       fc3
fc4                 pshs      x
                    leax      tmpbuf,u
                    pshs      x
                    cmpy      ,s++
                    bne       fc5
                    lda       #'.
                    sta       ,y+
fc5                 lda       #'/
                    sta       ,y+
                    ldx       2,s
fc6                 lda       ,x+
                    sta       ,y+
                    bne       fc6
                    leax      tmpbuf,u
                    leay      pathbuf,u
                    lbsr      fixpath
                    leay      cmdpath,u
                    lbsr      strcpy
                    lbsr      tryfork
                    puls      x
                    bcc       fc.done
                    cmpb      #E$PNNF
                    bne       fc.err
                    lda       ,x
                    beq       fc.err
                    leax      1,x
                    bra       fc2
fc.err              orcc      #Carry
fc.done             puls      x
                    bcc       fc9
                    lbsr      perr
                    lda       #126
                    cmpb      #E$PNNF
                    bne       fc.d1
                    lda       #127
fc.d1               sta       <status
                    clr       <lastpid
                    rts
fc9                 sta       <lastpid
                    ldb       <npl
                    cmpb      #MAXPL
                    bhs       fc9a
                    leax      plpid,u
                    sta       b,x
                    inc       <npl
fc9a                rts
testnm              fcn       "test"
pathnm              fcc       "PATH"
defpath             fcn       "/bin:/usr/bin"

strcpy              pshs      a,x,y
scp1                lda       ,x+
                    sta       ,y+
                    bne       scp1
                    puls      a,x,y,pc

tryfork             leax      cmdpath,u
                    bsr       fork1
                    bcc       tf9
                    cmpb      #E$BMID
                    bne       tf.e
                    leax      cmdpath,u
                    lbsr      strlen
                    addd      #1
                    pshs      d
                    addd      <parlen
                    cmpd      #PARSZ
                    bhi       tf.full
                    leax      parbuf,u
                    ldd       <parlen
                    leax      d,x
                    tfr       x,y
                    ldd       ,s
                    leay      d,y
                    ldd       <parlen
                    pshs      d
tf1                 lda       ,-x
                    sta       ,-y
                    ldd       ,s
                    subd      #1
                    std       ,s
                    bne       tf1
                    leas      2,s
                    ldd       ,s
                    addd      <parlen
                    std       <parlen
                    leax      cmdpath,u
                    leay      parbuf,u
tf2                 lda       ,x+
                    beq       tf3
                    sta       ,y+
                    bra       tf2
tf3                 lda       #C$SPAC
                    sta       ,y
                    leas      2,s
                    leax      shname,pcr
                    bsr       fork1
                    bcc       tf9
tf.e                orcc      #Carry
tf9                 rts
tf.full             leas      2,s
                    ldb       #E$MemFul
                    orcc      #Carry
                    rts

fork1               pshs      u
                    ldy       <parlen
                    leau      parbuf,u
                    clra
                    clrb
                    os9       F$Fork
                    puls      u,pc
