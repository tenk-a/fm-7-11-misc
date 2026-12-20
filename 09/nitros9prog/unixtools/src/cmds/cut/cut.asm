* cut: parts of lines

                    use       unixtools.inc

edition             set       1

ARGMAX              set       64
INSZ                set       255
LINESZ              set       256

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/invar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
o.c                 rmb       2
o.f                 rmb       2
o.d                 rmb       2
o.s                 rmb       1
delim               rmb       1
status              rmb       1
from                rmb       1
pos                 rmb       1
first               rmb       1
bits                rmb       32
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
line                rmb       LINESZ
                    rmb       150
size                equ       .

name                fcs       /cut/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/in.asm
                    use       lib/inopen.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/path.asm
                    use       lib/opt.asm

opttab              fcb       'c+$80,o.c
                    fcb       'f+$80,o.f
                    fcb       'd+$80,o.d
                    fcb       's,o.s
                    fcb       0
dash                fcn       "-"

main                leay      opttab,pcr
                    lbsr      options
                    lbcs      main.e
                    leay      ,x
                    lda       #9
                    sta       <delim
                    ldx       <o.d
                    beq       main1
                    lda       ,x
                    sta       <delim
main1               ldx       <o.c
                    bne       main2
                    ldx       <o.f
                    lbeq      main.e
main2               lbsr      list
                    lbcs      main.bad
                    tst       <argc
                    bne       main3
                    leax      dash,pcr
                    bsr       cutf
                    bra       main9
main3               ldx       ,y++
                    beq       main9
                    bsr       cutf
                    bra       main3
main9               ldb       <status
                    rts
main.bad            ldb       #E$IllArg
                    lbsr      perr
main.e              ldb       #EXIT_FAIL
                    rts

cutf                pshs      x,y
                    lbsr      openin
                    bcc       cf1
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
                    puls      x,y,pc
cf1                 leax      line,u
                    ldd       #LINESZ
                    lbsr      getline
                    bcs       cf9
                    tst       <o.c+1
                    bne       cf2
                    tst       <o.c
                    bne       cf2
                    bsr       fields
                    bra       cf1
cf2                 bsr       chars
                    bra       cf1
cf9                 lbsr      closein
                    puls      x,y,pc

chars               leax      line,u
                    clr       <pos
ch1                 lda       ,x+
                    beq       ch9
                    inc       <pos
                    pshs      a
                    lda       <pos
                    bsr       bit
                    puls      a
                    beq       ch1
                    lbsr      putc
                    bra       ch1
ch9                 lbra      putnl

fields              leax      line,u
                    lda       <delim
fd0                 tst       ,x
                    beq       fd.none
                    cmpa      ,x+
                    bne       fd0
                    leax      line,u
                    lda       #1
                    sta       <pos
                    sta       <first
fd1                 lda       <pos
                    bsr       bit
                    beq       fd4
                    tst       <first
                    bne       fd2
                    lda       <delim
                    lbsr      putc
fd2                 clr       <first
fd3                 lda       ,x+
                    beq       fd9
                    cmpa      <delim
                    beq       fd5
                    lbsr      putc
                    bra       fd3
fd4                 lda       ,x+
                    beq       fd9
                    cmpa      <delim
                    bne       fd4
fd5                 inc       <pos
                    bne       fd1
fd9                 lbra      putnl
fd.none             tst       <o.s
                    bne       fd.n9
                    leax      line,u
                    lbsr      puts
                    lbra      putnl
fd.n9               rts

bit                 pshs      b,x
                    tfr       a,b
                    lsrb
                    lsrb
                    lsrb
                    leax      bits,u
                    abx
                    anda      #7
                    ldb       #1
bit1                tsta
                    beq       bit2
                    aslb
                    deca
                    bra       bit1
bit2                andb      ,x
                    puls      b,x,pc

list                pshs      y
ls1                 clr       <from
                    lda       ,x
                    cmpa      #'-
                    bne       ls2
                    lda       #1
                    sta       <from
                    leax      1,x
                    bra       ls3
ls2                 lbsr      atou
                    bcs       ls.bad
                    tsta
                    bne       ls.bad
                    tstb
                    beq       ls.bad
                    stb       <from
                    lda       ,x
                    cmpa      #'-
                    bne       ls5
                    leax      1,x
                    lda       ,x
                    beq       ls.end
                    cmpa      #',
                    beq       ls.end
ls3                 lbsr      atou
                    bcs       ls.bad
                    tsta
                    bne       ls.bad
                    bra       ls6
ls.end              ldb       #255
                    bra       ls6
ls5                 ldb       <from
ls6                 cmpb      <from
                    blo       ls.bad
                    lda       <from
ls7                 pshs      a,b
                    bsr       setbit
                    puls      a,b
                    cmpa      #255
                    beq       ls8
                    pshs      b
                    cmpa      ,s+
                    beq       ls8
                    inca
                    bra       ls7
ls8                 lda       ,x+
                    beq       ls.ok
                    cmpa      #',
                    beq       ls1
ls.bad              orcc      #Carry
                    puls      y,pc
ls.ok               andcc     #^Carry
                    puls      y,pc

setbit              tfr       a,b
                    lsrb
                    lsrb
                    lsrb
                    leay      bits,u
                    leay      b,y
                    anda      #7
                    ldb       #1
sb1                 tsta
                    beq       sb2
                    aslb
                    deca
                    bra       sb1
sb2                 orb       ,y
                    stb       ,y
                    rts

                    emod
eom                 equ       *
                    end
