* date: write or set the date and time

                    use       unixtools.inc

edition             set       1

ARGMAX              set       4

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
o.s                 rmb       2
tm                  rmb       6
year                rmb       2
ops                 rmb       2
                    use       lib/bufs.asm
                    rmb       150
size                equ       .

name                fcs       /date/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/err.asm
                    use       lib/str.asm
                    use       lib/opt.asm

opttab              fcb       's+$80,o.s
                    fcb       0
deffmt              fcn       "%a %b %e %H:%M:%S %Y"
months              fcc       "JanFebMarAprMayJunJulAugSepOctNovDec"
days                fcc       "SunMonTueWedThuFriSat"
mtab                fcb       0,3,2,5,0,3,5,1,4,6,2,4
ydays               fdb       0,31,59,90,120,151,181,212,243,273,304,334

main                leay      opttab,pcr
                    lbsr      options
                    lbcs      main.e
                    stx       <ops
                    leax      tm,u
                    os9       F$Time
                    ldb       tm,u
                    clra
                    addd      #1900
                    std       <year
                    ldx       <o.s
                    lbne      set
                    leax      deffmt,pcr
                    ldy       [ops,u]
                    beq       fmt
                    lda       ,y
                    cmpa      #'+
                    lbne      main.e
                    leax      1,y

fmt                 lda       ,x+
                    beq       fmt9
                    cmpa      #'%
                    beq       fmt1
fmt0                lbsr      putc
                    bra       fmt
fmt1                lda       ,x+
                    beq       fmt9
                    pshs      x
                    bsr       conv
                    puls      x
                    bra       fmt
fmt9                lbsr      putnl
                    clrb
                    rts

conv                cmpa      #'Y
                    bne       cv1
                    ldd       <year
                    lbra      put4
cv1                 cmpa      #'y
                    bne       cv2
                    ldb       tm,u
                    bra       cv.2y
cv2                 cmpa      #'m
                    bne       cv3
                    ldb       tm+1,u
                    lbra      put2
cv3                 cmpa      #'d
                    bne       cv4
                    ldb       tm+2,u
                    lbra      put2
cv4                 cmpa      #'e
                    bne       cv5
                    ldb       tm+2,u
                    cmpb      #10
                    lbhs      put2
                    lda       #C$SPAC
                    lbsr      putc
                    tfr       b,a
                    adda      #'0
                    lbra      putc
cv5                 cmpa      #'H
                    bne       cv6
                    ldb       tm+3,u
                    lbra      put2
cv6                 cmpa      #'M
                    bne       cv7
                    ldb       tm+4,u
                    lbra      put2
cv7                 cmpa      #'S
                    bne       cv8
                    ldb       tm+5,u
                    lbra      put2
cv8                 cmpa      #'b
                    bne       cv9
                    ldb       tm+1,u
                    decb
                    leax      months,pcr
                    lbra      put3
cv9                 cmpa      #'a
                    bne       cv10
                    lbsr      wday
                    leax      days,pcr
                    lbra      put3
cv10                cmpa      #'j
                    bne       cv11
                    lbsr      yday
                    cmpd      #100
                    bhs       cv10b
                    pshs      d
                    lda       #'0
                    lbsr      putc
                    puls      d
                    cmpd      #10
                    bhs       cv10b
                    pshs      d
                    lda       #'0
                    lbsr      putc
                    puls      d
cv10b               clr       <putw
                    lbra      putu
cv11                cmpa      #'T
                    bne       cv12
                    leax      fT,pcr
                    lbra      fmtin
cv12                cmpa      #'D
                    bne       cv13
                    leax      fD,pcr
                    lbra      fmtin
cv13                cmpa      #'F
                    bne       cv14
                    leax      fF,pcr
                    lbra      fmtin
cv14                cmpa      #'n
                    bne       cv15
                    lda       #NL
                    lbra      putc
cv15                cmpa      #'t
                    bne       cv16
                    lda       #9
                    lbra      putc
cv16                pshs      a
                    cmpa      #'%
                    beq       cv17
                    lda       #'%
                    lbsr      putc
cv17                puls      a
                    lbra      putc
cv.2y               cmpb      #100
                    blo       cv.2y1
                    subb      #100
                    bra       cv.2y
cv.2y1              lbra      put2
fT                  fcn       "%H:%M:%S"
fD                  fcn       "%m/%d/%y"
fF                  fcn       "%Y-%m-%d"

fmtin               lda       ,x+
                    beq       fmi9
                    cmpa      #'%
                    bne       fmi1
                    lda       ,x+
                    pshs      x
                    lbsr      conv
                    puls      x
                    bra       fmtin
fmi1                lbsr      putc
                    bra       fmtin
fmi9                rts

put2                lda       #'0-1
p21                 inca
                    subb      #10
                    bcc       p21
                    lbsr      putc
                    addb      #10+'0
                    tfr       b,a
                    lbra      putc
put4                lbsr      utoa
                    lbra      puts
put3                lda       #3
                    mul
                    abx
                    ldb       #3
p31                 lda       ,x+
                    lbsr      putc
                    decb
                    bne       p31
                    rts

wday                ldd       <year
                    ldx       #0
                    pshs      d
                    lda       tm+1,u
                    cmpa      #3
                    bhs       wd1
                    ldd       ,s
                    subd      #1
                    std       ,s
wd1                 ldd       ,s
                    lsra
                    rorb
                    lsra
                    rorb
                    addd      ,s
                    pshs      d
                    ldd       2,s
                    ldx       #100
                    bsr       div
                    pshs      x
                    ldd       2,s
                    subd      ,s++
                    std       ,s
                    ldd       2,s
                    ldx       #400
                    bsr       div
                    tfr       x,d
                    addd      ,s
                    std       ,s
                    ldb       tm+1,u
                    decb
                    leax      mtab,pcr
                    ldb       b,x
                    clra
                    addd      ,s
                    addb      tm+2,u
                    adca      #0
                    ldx       #7
                    bsr       div
                    leas      4,s
                    rts

div                 pshs      x
                    ldx       #0
dv1                 cmpd      ,s
                    blo       dv9
                    subd      ,s
                    leax      1,x
                    bra       dv1
dv9                 leas      2,s
                    rts

yday                ldb       tm+1,u
                    decb
                    aslb
                    leax      ydays,pcr
                    ldd       b,x
                    addb      tm+2,u
                    adca      #0
                    pshs      d
                    lda       tm+1,u
                    cmpa      #3
                    blo       yd9
                    ldd       <year
                    andb      #3
                    bne       yd9
                    ldd       ,s
                    addd      #1
                    std       ,s
yd9                 puls      d,pc

set                 lbsr      atou
                    bcs       set.bad
                    lda       ,x
                    cmpa      #'-
                    bne       set2
                    subd      #1900
                    stb       tm,u
                    leax      1,x
                    lbsr      atou
                    bcs       set.bad
                    stb       tm+1,u
                    lda       ,x+
                    cmpa      #'-
                    bne       set.bad
                    lbsr      atou
                    bcs       set.bad
                    stb       tm+2,u
                    lda       ,x+
                    beq       set1
                    cmpa      #C$SPAC
                    bne       set.bad
                    bra       set1a
set1                ldx       [ops,u]
                    beq       set.bad
set1a               lbsr      atou
                    bcs       set.bad
set2                stb       tm+3,u
                    lda       ,x+
                    cmpa      #':
                    bne       set.bad
                    lbsr      atou
                    bcs       set.bad
                    stb       tm+4,u
                    clr       tm+5,u
                    lda       ,x+
                    beq       set3
                    cmpa      #':
                    bne       set.bad
                    lbsr      atou
                    bcs       set.bad
                    stb       tm+5,u
set3                leax      tm,u
                    os9       F$STime
                    bcs       set.err
                    clrb
                    rts
set.bad             ldb       #E$IllArg
set.err             ldx       <o.s
                    lbsr      perr
main.e              ldb       #EXIT_FAIL
                    rts

                    emod
eom                 equ       *
                    end
