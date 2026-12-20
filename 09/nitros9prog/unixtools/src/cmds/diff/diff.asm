* diff: the lines that differ between two files

                    use       unixtools.inc

edition             set       1

ARGMAX              set       4
RDSZ                set       256

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
o.q                 rmb       1
dlcr                rmb       1
status              rmb       1
path                rmb       1
f1                  rmb       2
f2                  rmb       2
top                 rmb       2
cur                 rmb       2
s2                  rmb       2
t1                  rmb       2
t2                  rmb       2
n1                  rmb       2
n2                  rmb       2
li                  rmb       2
lj                  rmb       2
li2                 rmb       2
lj2                 rmb       2
dist                rmb       2
dofs                rmb       2
hash                rmb       2
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
                    rmb       200
size                equ       .

name                fcs       /diff/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/path.asm
                    use       lib/opt.asm

opttab              fcb       'q,o.q
                    fcb       0
files               fcn       "Files "
and                 fcn       " and "
differ              fcn       " differ"
dashes              fcn       "---"

main                leay      opttab,pcr
                    lbsr      options
                    lbcs      main.e
                    lda       <argc
                    cmpa      #2
                    beq       main0
                    ldb       #E$IllArg
                    ldx       #0
                    lbsr      perr
                    lbra      main.e
main0               ldd       ,x
                    std       <f1
                    ldd       2,x
                    std       <f2
                    ldd       <pend
                    std       <cur
                    clra
                    clrb
                    os9       F$Mem
                    lbcs      main.e
                    sty       <top
                    ldx       <f1
                    lbsr      rdfile
                    lbcs      main.e
                    pshs      x,y
                    ldx       <f2
                    lbsr      rdfile
                    lbcs      main.e2
                    stx       <s2
                    pshs      y
                    ldx       2,s
                    ldy       4,s
                    lbsr      mktab
                    lbcs      main.mem
                    stx       <t1
                    std       <n1
                    ldx       <s2
                    puls      y
                    lbsr      mktab
                    lbcs      main.mem
                    stx       <t2
                    std       <n2
                    leas      4,s
mn1                 ldd       <li
                    cmpd      <n1
                    bhs       mn3
                    ldd       <lj
                    cmpd      <n2
                    bhs       mn3
                    ldd       <li
                    ldx       <lj
                    lbsr      eqij
                    bne       mn3
                    ldd       <li
                    addd      #1
                    std       <li
                    ldd       <lj
                    addd      #1
                    std       <lj
                    bra       mn1
mn3                 ldd       <li
                    cmpd      <n1
                    blo       mn4
                    ldd       <lj
                    cmpd      <n2
                    lbhs      main9
mn4                 ldd       #1
                    std       <dist
mn5                 ldd       #0
                    std       <dofs
mn6                 ldd       <li
                    addd      <dofs
                    std       <li2
                    ldd       <dist
                    subd      <dofs
                    addd      <lj
                    std       <lj2
                    ldd       <li2
                    cmpd      <n1
                    bhi       mn8
                    ldd       <lj2
                    cmpd      <n2
                    bhi       mn8
                    beq       mn7
                    ldd       <li2
                    cmpd      <n1
                    beq       mn8
                    ldd       <li2
                    ldx       <lj2
                    lbsr      eqij
                    beq       mn.found
                    bra       mn8
mn7                 ldd       <li2
                    cmpd      <n1
                    beq       mn.found
mn8                 ldd       <dofs
                    addd      #1
                    std       <dofs
                    cmpd      <dist
                    bls       mn6
                    ldd       <dist
                    addd      #1
                    std       <dist
                    bra       mn5
mn.found            lda       #1
                    sta       <status
                    tst       <o.q
                    bne       mn.q
                    lbsr      hunk
                    ldd       <li2
                    std       <li
                    ldd       <lj2
                    std       <lj
                    lbra      mn1
mn.q                leax      files,pcr
                    lbsr      puts
                    ldx       <f1
                    lbsr      puts
                    leax      and,pcr
                    lbsr      puts
                    ldx       <f2
                    lbsr      puts
                    leax      differ,pcr
                    lbsr      puts
                    lbsr      putnl
main9               ldb       <status
                    rts
main.mem            ldb       #E$MemFul
                    ldx       #0
                    lbsr      perr
main.e2             leas      4,s
main.e              ldb       #2
                    lbra      exit

rdfile              pshs      x
                    clr       <dlcr
                    lbsr      open
                    bcs       rf.x
                    sta       <path
                    ldx       <cur
                    pshs      x
rf1                 ldd       #RDSZ+1
                    lbsr      room
                    bcs       rf.mem
                    lda       <path
                    ldx       <cur
                    ldy       #RDSZ
                    os9       I$Read
                    bcs       rf2
                    ldx       <cur
                    lbsr      normch
                    tfr       y,d
                    addd      <cur
                    std       <cur
                    bra       rf1
rf2                 cmpb      #E$EOF
                    bne       rf.err
                    lda       <path
                    beq       rf3
                    os9       I$Close
rf3                 ldx       <cur
                    cmpx      ,s
                    beq       rf4
                    lda       -1,x
                    cmpa      #NL
                    beq       rf4
                    lda       #NL
                    sta       ,x+
                    stx       <cur
rf4                 puls      x
                    ldy       <cur
                    leas      2,s
                    andcc     #^Carry
                    rts
rf.mem              ldb       #E$MemFul
rf.err              leas      2,s
                    ldx       ,s
                    lbsr      perr
rf.x                puls      x
                    orcc      #Carry
                    rts

normch              pshs      x,u
                    leau      ,x
                    cmpy      #0
                    beq       nc9
nc1                 lda       ,x+
                    cmpa      #C$LF
                    bne       nc2
                    tst       <dlcr
                    beq       nc3
                    clr       <dlcr
                    bra       nc5
nc2                 cmpa      #C$CR
                    bne       nc4
                    ldb       #1
                    stb       <dlcr
                    lda       #NL
                    bra       nc6
nc3                 lda       #NL
                    bra       nc6
nc4                 clr       <dlcr
nc6                 sta       ,u+
nc5                 leay      -1,y
                    bne       nc1
nc9                 tfr       u,d
                    subd      ,s
                    tfr       d,y
                    puls      x,u,pc

open                lda       ,x
                    cmpa      #'-
                    bne       op1
                    tst       1,x
                    bne       op1
                    clra
                    rts
op1                 pshs      x
                    leay      pathbuf,u
                    lbsr      fixpath
                    lda       #READ.
                    os9       I$Open
                    puls      x
                    bcc       op9
                    lbsr      perr
                    orcc      #Carry
op9                 rts

room                pshs      d,x,y
                    addd      <cur
                    bcs       rm.no
                    cmpd      <top
                    bls       rm.yes
                    addd      #$400
                    bcs       rm.no
                    pshs      u
                    subd      ,s++
                    os9       F$Mem
                    bcs       rm.no
                    sty       <top
                    ldd       ,s
                    addd      <cur
                    cmpd      <top
                    bhi       rm.no
rm.yes              andcc     #^Carry
                    puls      d,x,y,pc
rm.no               orcc      #Carry
                    puls      d,x,y,pc

mktab               pshs      x,y
                    ldx       <cur
                    pshs      x
                    ldd       #0
                    pshs      d
                    ldx       4,s
mk1                 cmpx      6,s
                    bhs       mk9
                    ldd       #4
                    bsr       room
                    bcs       mk.no
                    ldy       <cur
                    stx       ,y
                    clr       <hash
                    clr       <hash+1
mk2                 ldb       ,x+
                    cmpb      #NL
                    beq       mk3
                    pshs      b
                    ldd       <hash
                    aslb
                    rola
                    adcb      #0
                    addb      ,s+
                    adca      #0
                    std       <hash
                    bra       mk2
mk3                 ldd       <hash
                    std       2,y
                    leay      4,y
                    sty       <cur
                    ldd       ,s
                    addd      #1
                    std       ,s
                    bra       mk1
mk9                 puls      d
                    puls      x
                    leas      4,s
                    andcc     #^Carry
                    rts
mk.no               leas      8,s
                    orcc      #Carry
                    rts

ent1                aslb
                    rola
                    aslb
                    rola
                    addd      <t1
                    tfr       d,x
                    rts
ent2                aslb
                    rola
                    aslb
                    rola
                    addd      <t2
                    tfr       d,x
                    rts

eqij                pshs      d,x,y
                    bsr       ent1
                    tfr       x,y
                    ldd       2,s
                    bsr       ent2
                    ldd       2,x
                    cmpd      2,y
                    bne       eq9
                    ldx       ,x
                    ldy       ,y
eq1                 lda       ,x+
                    cmpa      ,y+
                    bne       eq9
                    cmpa      #NL
                    bne       eq1
eq9                 puls      d,x,y,pc

hunk                ldd       <li2
                    cmpd      <li
                    beq       hk.add
                    ldd       <lj2
                    cmpd      <lj
                    beq       hk.del
                    ldd       <li
                    addd      #1
                    ldx       <li2
                    bsr       rng
                    lda       #'c
                    lbsr      putc
                    ldd       <lj
                    addd      #1
                    ldx       <lj2
                    bsr       rng
                    lbsr      putnl
                    bsr       lines1
                    leax      dashes,pcr
                    lbsr      puts
                    lbsr      putnl
                    bra       lines2
hk.add              ldd       <li
                    lbsr      putu
                    lda       #'a
                    lbsr      putc
                    ldd       <lj
                    addd      #1
                    ldx       <lj2
                    bsr       rng
                    lbsr      putnl
                    bra       lines2
hk.del              ldd       <li
                    addd      #1
                    ldx       <li2
                    bsr       rng
                    lda       #'d
                    lbsr      putc
                    ldd       <lj
                    lbsr      putu
                    lbsr      putnl
                    bra       lines1

rng                 pshs      x
                    lbsr      putu
                    cmpd      ,s
                    beq       rg9
                    lda       #',
                    lbsr      putc
                    ldd       ,s
                    lbsr      putu
rg9                 puls      x,pc

lines1              ldd       <li
ln1                 cmpd      <li2
                    bhs       ln9
                    pshs      d
                    bsr       ent1
                    lda       #'<
                    bsr       pline
                    puls      d
                    addd      #1
                    bra       ln1
lines2              ldd       <lj
ln2                 cmpd      <lj2
                    bhs       ln9
                    pshs      d
                    bsr       ent2
                    lda       #'>
                    bsr       pline
                    puls      d
                    addd      #1
                    bra       ln2
ln9                 rts

pline               lbsr      putc
                    lda       #C$SPAC
                    lbsr      putc
                    ldx       ,x
pl1                 lda       ,x+
                    cmpa      #NL
                    beq       pl9
                    lbsr      putc
                    bra       pl1
pl9                 lbra      putnl

                    emod
eom                 equ       *
                    end
