* printf: write with a format

                    use       unixtools.inc

edition             set       1

ARGMAX              set       32

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
ap                  rmb       2
argused             rmb       1
lpad                rmb       1
zpad                rmb       1
width               rmb       1
neg                 rmb       1
val                 rmb       2
status              rmb       1
                    use       lib/bufs.asm
nbuf                rmb       20
                    rmb       150
size                equ       .

name                fcs       /printf/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/err.asm
                    use       lib/str.asm

empty               fcb       0
hexl                fcc       "0123456789abcdef"
hexu                fcc       "0123456789ABCDEF"

main                leay      argv,u
                    ldx       ,y++
                    beq       main.e
                    sty       <ap
main1               clr       <argused
                    pshs      x
                    bsr       format
                    puls      x
                    tst       <argused
                    beq       main9
                    ldy       <ap
                    ldd       ,y
                    bne       main1
main9               ldb       <status
                    rts
main.e              ldb       #EXIT_FAIL
                    rts

format              lda       ,x+
                    beq       fm9
                    cmpa      #'\
                    bne       fm1
                    lbsr      escape
                    lbsr      putc
                    bra       format
fm1                 cmpa      #'%
                    beq       fm2
                    lbsr      putc
                    bra       format
fm2                 clr       <lpad
                    clr       <zpad
                    clr       <width
                    lda       ,x
                    cmpa      #'%
                    bne       fm3
                    leax      1,x
                    lbsr      putc
                    bra       format
fm3                 lda       ,x
                    cmpa      #'-
                    bne       fm4
                    inc       <lpad
                    leax      1,x
                    bra       fm3
fm4                 cmpa      #'0
                    bne       fm5
                    inc       <zpad
                    leax      1,x
                    bra       fm3
fm5                 lda       ,x
                    suba      #'0
                    blo       fm6
                    cmpa      #9
                    bhi       fm6
                    leax      1,x
                    pshs      a
                    lda       <width
                    ldb       #10
                    mul
                    addb      ,s+
                    stb       <width
                    bra       fm5
fm6                 lda       ,x+
                    beq       fm9
                    pshs      x
                    bsr       conv
                    puls      x
                    bra       format
fm9                 rts

conv                pshs      a
                    ldy       <ap
                    ldx       ,y
                    bne       cv0
                    leax      empty,pcr
                    bra       cv0a
cv0                 leay      2,y
                    sty       <ap
                    inc       <argused
cv0a                puls      a
                    cmpa      #'s
                    bne       cv1
                    lbra      field
cv1                 cmpa      #'c
                    bne       cv2
                    lda       ,x
                    beq       cv1a
                    clr       1,x
cv1a                lbra      field
cv2                 pshs      a
                    clr       <neg
                    lda       ,x
                    cmpa      #'-
                    bne       cv3
                    inc       <neg
                    leax      1,x
cv3                 ldd       #0
                    tst       ,x
                    beq       cv4
                    lbsr      atou
                    bcs       cv.bad
                    tst       ,x
                    beq       cv4
cv.bad              lda       #EXIT_FAIL
                    sta       <status
                    ldd       #0
cv4                 tst       <neg
                    beq       cv5
                    pshs      d
                    ldd       #0
                    subd      ,s++
cv5                 std       <val
                    clr       <neg
                    leax      nbuf+19,u
                    clr       ,x
                    puls      a
                    cmpa      #'d
                    beq       cv.dec
                    cmpa      #'i
                    beq       cv.dec
                    cmpa      #'u
                    beq       cv.u
                    cmpa      #'o
                    beq       cv.oct
                    cmpa      #'x
                    beq       cv.hex
                    cmpa      #'X
                    beq       cv.hex
                    lbra      putc
cv.dec              ldd       <val
                    bpl       cv.u1
                    inc       <neg
                    pshs      d
                    ldd       #0
                    subd      ,s++
                    bra       cv.u1
cv.u                ldd       <val
cv.u1               lbsr      utoa
                    tst       <neg
                    beq       cv.out
                    lda       #'-
                    sta       ,-x
                    bra       cv.out
cv.oct              ldd       <val
co1                 pshs      d
                    andb      #7
                    addb      #'0
                    stb       ,-x
                    puls      d
                    lsra
                    rorb
                    lsra
                    rorb
                    lsra
                    rorb
                    cmpd      #0
                    bne       co1
                    bra       cv.out
cv.hex              leay      hexl,pcr
                    cmpa      #'x
                    beq       ch0
                    leay      hexu,pcr
ch0                 ldd       <val
ch1                 pshs      d
                    andb      #15
                    lda       b,y
                    sta       ,-x
                    puls      d
                    lsra
                    rorb
                    lsra
                    rorb
                    lsra
                    rorb
                    lsra
                    rorb
                    cmpd      #0
                    bne       ch1
cv.out              tst       <zpad
                    beq       field
                    lbsr      strlen
                    pshs      b
                    lda       <width
                    suba      ,s+
                    bls       field
                    ldb       ,x
                    cmpb      #'-
                    bne       cz1
                    leax      1,x
                    pshs      a
                    lda       #'-
                    lbsr      putc
                    puls      a
                    dec       <width
cz1                 pshs      a
                    lda       #'0
                    lbsr      putc
                    dec       <width
                    puls      a
                    deca
                    bne       cz1

field               lbsr      strlen
                    pshs      b
                    lda       <width
                    suba      ,s+
                    bls       fd2
                    tst       <lpad
                    bne       fd3
fd1                 pshs      a
                    lda       #C$SPAC
                    lbsr      putc
                    puls      a
                    deca
                    bne       fd1
fd2                 lbra      puts
fd3                 lbsr      puts
fd4                 pshs      a
                    lda       #C$SPAC
                    lbsr      putc
                    puls      a
                    deca
                    bne       fd4
                    rts

escape              lda       ,x+
                    cmpa      #'n
                    bne       es1
                    lda       #NL
                    rts
es1                 cmpa      #'t
                    bne       es2
                    lda       #9
                    rts
es2                 cmpa      #'r
                    bne       es3
                    lda       #C$CR
                    rts
es3                 cmpa      #'0
                    blo       es8
                    cmpa      #'7
                    bhi       es8
                    suba      #'0
                    pshs      a
                    ldb       #2
es4                 lda       ,x
                    suba      #'0
                    blo       es5
                    cmpa      #7
                    bhi       es5
                    leax      1,x
                    pshs      a
                    lda       1,s
                    asla
                    asla
                    asla
                    adda      ,s+
                    sta       ,s
                    decb
                    bne       es4
es5                 puls      a,pc
es8                 tsta
                    bne       es9
                    leax      -1,x
                    lda       #'\
es9                 rts

                    emod
eom                 equ       *
                    end
