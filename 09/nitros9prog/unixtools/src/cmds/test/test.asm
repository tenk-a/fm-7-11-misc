* test: check files and compare strings and numbers

                    use       unixtools.inc

edition             set       1

ARGMAX              set       8

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
neg                 rmb       1
badnum              rmb       1
                    use       lib/bufs.asm
pathbuf             rmb       PATHMAX
                    rmb       150
size                equ       .

name                fcs       /test/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/path.asm

binops              fcn       "="
                    fdb       b.seq-*
                    fcn       "!="
                    fdb       b.sne-*
                    fcn       "-eq"
                    fdb       b.eq-*
                    fcn       "-ne"
                    fdb       b.ne-*
                    fcn       "-lt"
                    fdb       b.lt-*
                    fcn       "-le"
                    fdb       b.le-*
                    fcn       "-gt"
                    fdb       b.gt-*
                    fcn       "-ge"
                    fdb       b.ge-*
                    fcb       0

main                leay      argv,u
                    lda       <argc
main1               cmpa      #4
                    bhi       bad
                    beq       main.n
                    cmpa      #3
                    bne       main2
                    ldx       2,y
                    lbsr      binop
                    tst       <badnum
                    bne       bad
                    bcc       result
                    cmpb      #1
                    lbeq      is.f
                    ldx       ,y
                    bsr       isnot
                    bne       bad
                    bra       main.n1
main2               cmpa      #2
                    bne       main3
                    ldx       ,y
                    bsr       isnot
                    beq       main.n2
                    lbsr      unary
                    bra       result
main3               tsta
                    beq       is.f
                    ldx       ,y
                    tst       ,x
                    beq       is.f
                    bra       is.t
main.n              ldx       ,y
                    bsr       isnot
                    bne       bad
main.n1             com       <neg
                    leay      2,y
                    lda       <argc
                    deca
                    sta       <argc
                    bra       main1
main.n2             com       <neg
                    leay      2,y
                    lda       #1
                    bra       main3

result              bcs       is.f
is.t                tst       <neg
                    bne       false1
true1               clrb
                    rts
is.f                tst       <neg
                    bne       true1
false1              ldb       #1
                    rts
bad                 ldb       #E$IllArg
                    ldx       #0
                    lbsr      perr
                    ldb       #2
                    rts

isnot               ldd       ,x
                    cmpd      #'!*256
                    rts

binop               pshs      x,y
                    leay      binops,pcr
bo1                 tst       ,y
                    beq       bo.no
                    ldx       ,s
bo2                 lda       ,x+
                    cmpa      ,y+
                    bne       bo3
                    tsta
                    bne       bo2
                    ldd       ,y
                    leay      d,y
                    ldx       2,s
                    jsr       ,y
                    puls      x,y,pc
bo3                 tst       -1,y
                    beq       bo4
bo3a                tst       ,y+
                    bne       bo3a
bo4                 leay      2,y
                    bra       bo1
bo.no               ldb       #2
                    orcc      #Carry
                    puls      x,y,pc

b.seq               bsr       scmp
                    bne       f.ret
t.ret               andcc     #^Carry
                    rts
b.sne               bsr       scmp
                    beq       f.ret
                    bra       t.ret
f.ret               ldb       #1
                    orcc      #Carry
                    rts
b.eq                bsr       ncmp
                    beq       t.ret
                    bra       f.ret
b.ne                bsr       ncmp
                    bne       t.ret
                    bra       f.ret
b.lt                bsr       ncmp
                    blt       t.ret
                    bra       f.ret
b.le                bsr       ncmp
                    ble       t.ret
                    bra       f.ret
b.gt                bsr       ncmp
                    bgt       t.ret
                    bra       f.ret
b.ge                bsr       ncmp
                    bge       t.ret
                    bra       f.ret

scmp                pshs      x,y
                    ldy       4,x
                    ldx       ,x
sc1                 lda       ,x+
                    cmpa      ,y+
                    bne       sc9
                    tsta
                    bne       sc1
sc9                 puls      x,y,pc

ncmp                pshs      x
                    ldx       4,x
                    bsr       atoi
                    pshs      d
                    ldx       2,s
                    ldx       ,x
                    bsr       atoi
                    cmpd      ,s++
                    puls      x,pc
atoi                lda       ,x
                    cmpa      #'-
                    bne       ai1
                    leax      1,x
                    bsr       ai1
                    pshs      d
                    ldd       #0
                    subd      ,s++
                    rts
ai1                 lbsr      atou
                    bcs       ai.bad
                    tst       ,x
                    bne       ai.bad
                    rts
ai.bad              inc       <badnum
                    ldd       #0
                    rts

unary               ldd       ,x
                    cmpd      #"-z
                    beq       u.z
                    cmpd      #"-n
                    beq       u.n
                    cmpd      #"-e
                    beq       u.e
                    cmpd      #"-f
                    beq       u.f
                    cmpd      #"-s
                    beq       u.s
                    cmpd      #"-d
                    beq       u.d
                    cmpd      #"-r
                    beq       u.r
                    cmpd      #"-w
                    beq       u.w
                    cmpd      #"-x
                    beq       u.x
                    leas      2,s
                    lbra      bad
u.d                 lda       #DIR.+READ.
                    bra       u.open
u.r                 lda       #READ.
                    bra       u.open
u.w                 lda       #WRITE.
                    bra       u.open
u.x                 lda       #EXEC.
                    bra       u.open
u.z                 ldx       2,y
                    tst       ,x
                    beq       t.ret
                    bra       f.ret
u.n                 ldx       2,y
                    tst       ,x
                    bne       t.ret
                    bra       f.ret
u.open              bsr       uopen
                    bcc       t.ret
                    cmpa      #DIR.+READ.
                    beq       f.ret
                    ora       #DIR.
                    bsr       uopen
                    rts
u.e                 lda       #READ.
                    bsr       uopen
                    bcc       t.ret
                    cmpb      #E$FNA
                    beq       t.ret
                    lda       #DIR.+READ.
                    bsr       uopen
                    bcc       t.ret
                    cmpb      #E$FNA
                    beq       t.ret
                    bra       f.ret
u.f                 lda       #DIR.+READ.
                    bsr       uopen
                    lbcc      f.ret
                    lda       #READ.
                    bsr       uopen
                    lbcc      t.ret
                    cmpb      #E$FNA
                    lbeq      t.ret
                    lbra      f.ret
u.s                 lda       #READ.
                    bsr       uopen1
                    lbcs      f.ret
                    pshs      a,u
                    ldb       #SS.Size
                    os9       I$GetStt
                    tfr       u,d
                    ldu       1,s
                    bcs       us.e
                    pshs      d,x
                    lda       4,s
                    os9       I$Close
                    ldd       ,s
                    bne       us.t
                    ldd       2,s
                    bne       us.t
                    leas      4,s
                    puls      a,u
                    lbra      f.ret
us.t                leas      4,s
                    puls      a,u
                    lbra      t.ret
us.e                puls      a,u
                    os9       I$Close
                    lbra      f.ret

uopen               bsr       uopen1
                    bcs       uo.r
                    os9       I$Close
                    andcc     #^Carry
uo.r                rts
uopen1              pshs      a,x,y
                    ldx       2,y
                    leay      pathbuf,u
                    lbsr      fixpath
                    lda       ,s
                    os9       I$Open
                    bcs       uo9
                    sta       ,s
uo9                 puls      a,x,y,pc

                    emod
eom                 equ       *
                    end
