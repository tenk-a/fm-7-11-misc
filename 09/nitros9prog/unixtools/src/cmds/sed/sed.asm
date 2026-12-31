* sed: a stream editor

                    use       unixtools.inc

edition             set       1

ARGMAX              set       64
INSZ                set       255
LINESZ              set       256
MAXC                set       16
POOLSZ              set       512

C.A1T               equ       0
C.A1                equ       1
C.A2T               equ       3
C.A2                equ       4
C.CMD               equ       6
C.RE                equ       7
C.REP               equ       9
C.FL                equ       11
C.SZ                equ       12

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/invar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
                    use       lib/regexvar.asm
o.n                 rmb       1
o.uE                rmb       1
o.e                 rmb       2
status              rmb       1
ncmd                rmb       1
poolp               rmb       2
args                rmb       2
nofile              rmb       1
inopen              rmb       1
lineno              rmb       2
last                rmb       1
have                rmb       1
deleted             rmb       1
quit                rmb       1
pfull               rmb       1
prevend             rmb       2
cur                 rmb       2
nxt                 rmb       2
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
line1               rmb       LINESZ
line2               rmb       LINESZ
obuf                rmb       LINESZ+64
cmds                rmb       MAXC*C.SZ
pool                rmb       POOLSZ
                    rmb       250
size                equ       .

name                fcs       /sed/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/in.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/path.asm
                    use       lib/opt.asm
                    use       lib/regex.asm

opttab              fcb       'n,o.n
                    fcb       'E,o.uE
                    fcb       'e+$80,o.e
                    fcb       0

main                leay      opttab,pcr
                    lbsr      options
                    lbcs      main.e
                    lda       <o.uE
                    sta       <rx.e
                    ldy       ,x
                    ldd       <o.e
                    bne       main1
                    tfr       y,d
                    leax      2,x
                    cmpd      #0
                    lbeq      main.e
main1               stx       <args
                    tfr       d,x
                    lbsr      parse
                    lbcs      main.bad
                    ldx       [args,u]
                    bne       main2
                    inc       <nofile
main2               leax      line1,u
                    stx       <cur
                    leax      line2,u
                    stx       <nxt
                    ldx       <nxt
                    lbsr      rdline
                    bcs       main9
                    inc       <have
main3               ldx       <cur
                    ldy       <nxt
                    stx       <nxt
                    sty       <cur
                    clr       <have
                    ldx       <nxt
                    lbsr      rdline
                    bcs       main4
                    inc       <have
main4               lda       <have
                    eora      #1
                    sta       <last
                    ldd       <lineno
                    addd      #1
                    std       <lineno
                    lbsr      cycle
                    tst       <quit
                    bne       main9
                    tst       <have
                    bne       main3
main9               ldb       <status
                    rts
main.bad            ldb       #E$IllArg
                    ldx       #0
                    lbsr      perr
main.e              ldb       #EXIT_FAIL
                    rts

cycle               clr       <deleted
                    clrb
cy1                 cmpb      <ncmd
                    bhs       cy8
                    pshs      b
                    lda       #C.SZ
                    mul
                    leay      cmds,u
                    leay      d,y
                    lbsr      selected
                    bne       cy7
                    lda       C.CMD,y
                    cmpa      #'d
                    bne       cy2
                    inc       <deleted
                    puls      b
                    rts
cy2                 cmpa      #'p
                    bne       cy3
                    ldx       <cur
                    lbsr      puts
                    lbsr      putnl
                    bra       cy7
cy3                 cmpa      #'q
                    bne       cy4
                    inc       <quit
                    puls      b
                    bra       cy8
cy4                 lbsr      subst
cy7                 puls      b
                    incb
                    bra       cy1
cy8                 tst       <o.n
                    bne       cy9
                    ldx       <cur
                    lbsr      puts
                    lbsr      putnl
cy9                 rts

selected            lda       C.A1T,y
                    beq       sl.yes
                    tst       C.A2T,y
                    bne       sl.range
                    leax      C.A1T,y
                    bra       addrm
sl.range            lda       C.FL,y
                    bmi       sl.in
                    leax      C.A1T,y
                    bsr       addrm
                    bne       sl.no
                    lda       C.FL,y
                    ora       #$80
                    sta       C.FL,y
                    lda       C.A2T,y
                    cmpa      #1
                    bne       sl.yes
                    ldd       C.A2,y
                    cmpd      <lineno
                    bhi       sl.yes
                    bra       sl.end
sl.in               leax      C.A2T,y
                    bsr       addrm
                    bne       sl.yes
sl.end              lda       C.FL,y
                    anda      #$7F
                    sta       C.FL,y
sl.yes              clra
                    rts
sl.no               lda       #1
                    rts

addrm               lda       ,x
                    cmpa      #1
                    bne       am2
                    ldd       1,x
                    cmpd      <lineno
                    rts
am2                 cmpa      #2
                    bne       am3
                    lda       <last
                    eora      #1
                    rts
am3                 pshs      y
                    ldy       1,x
                    ldx       <cur
                    lbsr      search
                    puls      y,pc

subst               pshs      y
                    ldx       <cur
                    leay      obuf,u
                    pshs      y
                    clr       ,-s
                    ldd       #$FFFF
                    std       <prevend
sb1                 pshs      x,y
                    ldy       7,s
                    ldy       C.RE,y
                    cmpx      <cur
                    beq       sb1c
                    lda       ,y
                    cmpa      #'^
                    bne       sb1c
                    lda       #1
                    bra       sb1d
sb1c                lbsr      search
sb1d                puls      x,y
                    bne       sb8
                    ldd       <rxbeg
                    cmpd      <rxend
                    bne       sb1b
                    cmpd      <prevend
                    bne       sb1b
                    lda       ,x+
                    beq       sb9a
                    lbsr      oput
                    bra       sb1
sb9a                leax      -1,x
                    bra       sb8
sb1b                ldd       <rxend
                    std       <prevend
                    pshs      x
sb2                 cmpx      <rxbeg
                    bhs       sb3
                    lda       ,x+
                    lbsr      oput
                    bra       sb2
sb3                 puls      x
                    inc       ,s
                    pshs      x
                    ldx       5,s
                    ldx       C.REP,x
sb4                 lda       ,x+
                    beq       sb6
                    cmpa      #'&
                    bne       sb5a
                    pshs      x
                    ldx       <rxbeg
sb5                 cmpx      <rxend
                    bhs       sb5e
                    lda       ,x+
                    lbsr      oput
                    bra       sb5
sb5e                puls      x
                    bra       sb4
sb5a                cmpa      #1
                    bne       sb5c
                    lda       #'&
                    bra       sb5b
sb5c                cmpa      #'\
                    bne       sb5b
                    lda       ,x+
                    beq       sb6
sb5b                lbsr      oput
                    bra       sb4
sb6                 puls      x
                    ldx       <rxend
                    cmpx      <rxbeg
                    bne       sb7
                    lda       ,x
                    beq       sb9
                    leax      1,x
                    lbsr      oput
sb7                 pshs      x
                    ldx       5,s
                    lda       C.FL,x
                    puls      x
                    bita      #1
                    beq       sb8
                    tst       ,x
                    bne       sb1
                    cmpx      <rxend
                    bne       sb1
sb8                 lda       ,x+
                    beq       sb9
                    lbsr      oput
                    bra       sb8
sb9                 clr       ,y
                    tst       ,s+
                    beq       sb.no
                    puls      x
                    ldy       <cur
sb10                lda       ,x+
                    sta       ,y+
                    bne       sb10
                    puls      y
                    lda       C.FL,y
                    bita      #2
                    beq       sb11
                    ldx       <cur
                    lbsr      puts
                    lbsr      putnl
sb11                rts
sb.no               leas      2,s
                    puls      y,pc
oput                pshs      x
                    leax      obuf+LINESZ-2,u
                    pshs      x
                    cmpy      ,s++
                    puls      x
                    bhs       op9
                    sta       ,y+
op9                 rts

rdline              tst       <inopen
                    bne       rd2
rd1                 lbsr      nextf
                    bcs       rd9
rd2                 ldd       #LINESZ
                    lbsr      getline
                    bcc       rd9
                    tst       <nofile
                    bne       rd.end
                    lda       <inpath
                    beq       rd3
                    os9       I$Close
rd3                 clr       <inopen
                    bra       rd1
rd.end              orcc      #Carry
rd9                 rts

nextf               pshs      x
                    tst       <nofile
                    beq       nf1
                    tst       <inopen
                    bne       nf.end
                    clr       <inpath
                    lbsr      inreset
                    inc       <inopen
                    bra       nf9
nf1                 ldx       [args,u]
                    beq       nf.end
                    ldd       <args
                    addd      #2
                    std       <args
                    lda       ,x
                    cmpa      #'-
                    bne       nf2
                    tst       1,x
                    bne       nf2
                    clr       <inpath
                    bra       nf3
nf2                 pshs      x
                    leay      pathbuf,u
                    lbsr      fixpath
                    lda       #READ.
                    os9       I$Open
                    puls      x
                    bcc       nf2a
                    lbsr      perr
                    lda       #2
                    sta       <status
                    bra       nf1
nf2a                sta       <inpath
nf3                 lbsr      inreset
                    inc       <inopen
nf9                 andcc     #^Carry
                    puls      x,pc
nf.end              orcc      #Carry
                    puls      x,pc

parse               leay      pool,u
                    sty       <poolp
pa1                 lda       ,x
                    beq       pa.ok
                    cmpa      #C$SPAC
                    beq       pa1a
                    cmpa      #';
                    beq       pa1a
                    cmpa      #C$CR
                    beq       pa1a
                    cmpa      #C$LF
                    bne       pa2
pa1a                leax      1,x
                    bra       pa1
pa2                 ldb       <ncmd
                    cmpb      #MAXC
                    lbhs      pa.bad
                    lda       #C.SZ
                    mul
                    leay      cmds,u
                    leay      d,y
                    inc       <ncmd
                    pshs      y
                    leay      C.A1T,y
                    bsr       paddr
                    lbcs      pa.bad1
                    lda       ,x
                    cmpa      #',
                    bne       pa3
                    leax      1,x
                    ldy       ,s
                    leay      C.A2T,y
                    bsr       paddr
                    lbcs      pa.bad1
                    ldy       ,s
                    tst       C.A2T,y
                    lbeq      pa.bad1
pa3                 puls      y
                    lda       ,x+
                    sta       C.CMD,y
                    cmpa      #'d
                    beq       pa1
                    cmpa      #'p
                    beq       pa1
                    cmpa      #'q
                    beq       pa1
                    cmpa      #'s
                    lbne      pa.bad
                    ldb       ,x+
                    lbeq      pa.bad
                    pshs      b
                    lbsr      pstr
                    std       C.RE,y
                    lbcs      pa.bad2
                    lbsr      pstr
                    std       C.REP,y
                    lbcs      pa.bad2
                    leas      1,s
pa4                 lda       ,x
                    cmpa      #'g
                    bne       pa5
                    lda       C.FL,y
                    ora       #1
                    sta       C.FL,y
                    leax      1,x
                    bra       pa4
pa5                 cmpa      #'p
                    bne       pa1
                    lda       C.FL,y
                    ora       #2
                    sta       C.FL,y
                    leax      1,x
                    bra       pa4
pa.ok               andcc     #^Carry
                    rts
pa.bad2             leas      1,s
                    bra       pa.bad
pa.bad1             leas      2,s
pa.bad              orcc      #Carry
                    rts

paddr               lda       ,x
                    cmpa      #'$
                    bne       pd1
                    leax      1,x
                    lda       #2
                    sta       ,y
                    bra       pd.ok
pd1                 cmpa      #'/
                    bne       pd2
                    leax      1,x
                    ldb       #'/
                    pshs      b
                    bsr       pstr
                    leas      1,s
                    bcs       pd.bad
                    std       1,y
                    lda       #3
                    sta       ,y
                    bra       pd.ok
pd2                 cmpa      #'0
                    blo       pd.ok
                    cmpa      #'9
                    bhi       pd.ok
                    pshs      y
                    lbsr      atou
                    puls      y
                    bcs       pd.bad
                    std       1,y
                    lda       #1
                    sta       ,y
pd.ok               andcc     #^Carry
                    rts
pd.bad              orcc      #Carry
                    rts

pstr                pshs      y
                    ldy       <poolp
                    pshs      y
pt1                 lda       ,x+
                    beq       pt.bad
                    cmpa      4+2,s
                    beq       pt9
                    cmpa      #'\
                    bne       pt3
                    lda       ,x+
                    beq       pt.bad
                    cmpa      4+2,s
                    beq       pt3
                    cmpa      #'n
                    bne       pt2
                    lda       #NL
                    bra       pt3
pt2                 cmpa      #'&
                    bne       pt2a
                    lda       #1
                    bra       pt3
pt2a                pshs      a
                    lda       #'\
                    bsr       ppool
                    puls      a
pt3                 bsr       ppool
                    bra       pt1
pt9                 clra
                    bsr       ppool
                    sty       <poolp
                    tst       <pfull
                    bne       pt.bad
                    puls      d
                    andcc     #^Carry
                    puls      y,pc
pt.bad              puls      d
                    orcc      #Carry
                    puls      y,pc
ppool               pshs      x
                    leax      pool+POOLSZ-1,u
                    pshs      x
                    cmpy      ,s++
                    puls      x
                    bhs       pp.full
                    sta       ,y+
                    rts
pp.full             inc       <pfull
                    rts

                    emod
eom                 equ       *
                    end
