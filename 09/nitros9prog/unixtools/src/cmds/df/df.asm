* df: free disk space

                    use       unixtools.inc

edition             set       1

ARGMAX              set       8

                    mod       eom,name,UT_TYLG,UT_ATRV,start,size

                    org       0
                    use       lib/crtvar.asm
                    use       lib/outvar.asm
                    use       lib/errvar.asm
                    use       lib/strvar.asm
status              rmb       1
dpath               rmb       1
total               rmb       4
free                rmb       4
mapn                rmb       2
clus                rmb       2
num                 rmb       4
                    use       lib/bufs.asm
dev                 rmb       36
devnm               rmb       32
sect                rmb       256
                    rmb       150
size                equ       .

name                fcs       /df/
                    fcb       edition

                    use       lib/crt.asm
                    use       lib/out.asm
                    use       lib/err.asm
                    use       lib/str.asm

header              fcn       "Filesystem 1K-blocks   Used  Available Use% Mounted on"
ddn                 fcn       "DD"

main                leax      header,pcr
                    lbsr      puts
                    lbsr      putnl
                    leay      argv,u
                    tst       <argc
                    bne       main1
                    leax      ddn,pcr
                    bsr       df1
                    bra       main9
main1               ldx       ,y++
                    beq       main9
                    pshs      y
                    bsr       df1
                    puls      y
                    bra       main1
main9               ldb       <status
                    rts

df1                 lda       ,x
                    cmpa      #'/
                    bne       df1b
                    leax      1,x
                    ldd       ,x
                    anda      #$DF
                    andb      #$DF
                    cmpd      #"DE
                    bne       df1b
                    lda       2,x
                    anda      #$DF
                    cmpa      #'V
                    bne       df1b
                    lda       3,x
                    cmpa      #'/
                    bne       df1b
                    leax      4,x
df1b                leay      devnm,u
df1c                lda       ,x+
                    beq       df1d
                    cmpa      #'/
                    beq       df1d
                    cmpa      #'a
                    blo       df1e
                    cmpa      #'z
                    bhi       df1e
                    suba      #$20
df1e                sta       ,y+
                    pshs      y
                    leay      devnm+30,u
                    cmpy      ,s
                    puls      y
                    bhi       df1c
df1d                clr       ,y
                    leay      dev,u
                    lda       #'/
                    sta       ,y+
                    leax      devnm,u
df2                 lda       ,x+
                    sta       ,y+
                    bne       df2
                    ldd       #'@*256
                    std       -1,y
                    leax      dev,u
                    lda       #READ.
                    os9       I$Open
                    lbcs      df.err
                    sta       <dpath
                    bsr       rsect
                    lbcs      df.cerr
                    leax      sect,u
                    clr       <total
                    ldd       DD.TOT,x
                    std       <total+1
                    lda       DD.TOT+2,x
                    sta       <total+3
                    ldd       DD.MAP,x
                    std       <mapn
                    ldd       DD.BIT,x
                    bne       df3
                    ldd       #1
df3                 std       <clus
                    ldd       #0
                    std       <free
                    std       <free+2
df4                 ldd       <mapn
                    beq       df8
                    bsr       rsect
                    bcs       df.cerr
                    leax      sect,u
                    ldb       #0
df5                 ldy       <mapn
                    beq       df8
                    leay      -1,y
                    sty       <mapn
                    lda       ,x+
                    pshs      b
                    ldb       #8
df6                 lsla
                    bcs       df7
                    pshs      a,b
                    ldd       <free+2
                    addd      <clus
                    std       <free+2
                    ldd       <free
                    adcb      #0
                    adca      #0
                    std       <free
                    puls      a,b
df7                 decb
                    bne       df6
                    puls      b
                    decb
                    bne       df5
                    bra       df4
df8                 lda       <dpath
                    os9       I$Close
                    lbra      show
df.cerr             pshs      b
                    lda       <dpath
                    os9       I$Close
                    puls      b
df.err              leax      devnm,u
                    lbsr      perr
                    lda       #EXIT_FAIL
                    sta       <status
                    rts

rsect               lda       <dpath
                    leax      sect,u
                    ldy       #256
                    os9       I$Read
                    rts

show                leax      dev,u
                    lbsr      strlen
                    leax      d,x
                    clr       -1,x
                    leax      dev,u
                    lbsr      puts
                    lbsr      strlen
                    negb
                    addb      #11
                    bls       sh1
sh0                 lda       #C$SPAC
                    lbsr      putc
                    decb
                    bne       sh0
sh1                 lda       #9
                    sta       <putw
                    leax      total,u
                    bsr       tokb
                    lbsr      putul
                    leax      total,u
                    leay      num,u
                    ldd       2,x
                    subd      <free+2
                    std       2,y
                    ldd       ,x
                    sbcb      <free+1
                    sbca      <free
                    std       ,y
                    lda       #7
                    sta       <putw
                    leax      num,u
                    bsr       tokb
                    lbsr      putul
                    lda       #11
                    sta       <putw
                    leax      free,u
                    bsr       tokb
                    lbsr      putul
                    lda       #4
                    sta       <putw
                    lbsr      percent
                    lbsr      putu
                    lda       #'%
                    lbsr      putc
                    lda       #C$SPAC
                    lbsr      putc
                    ldd       devnm,u
                    cmpd      #"DD
                    bne       sh2
                    tst       devnm+2,u
                    bne       sh2
                    lda       #'/
                    lbsr      putc
                    bra       sh3
sh2                 leax      dev,u
                    lbsr      puts
sh3                 lbra      putnl

tokb                ldd       2,x
                    addd      #3
                    std       num+2,u
                    ldd       ,x
                    adcb      #0
                    adca      #0
                    std       num,u
                    leax      num,u
                    ldb       #2
tk1                 lsr       ,x
                    ror       1,x
                    ror       2,x
                    ror       3,x
                    decb
                    bne       tk1
                    rts

percent             ldd       <total+2
                    beq       pc0
                    ldx       #0
                    addd      #99
pc1                 cmpd      #100
                    blo       pc2
                    subd      #100
                    leax      1,x
                    bra       pc1
pc2                 pshs      x
                    ldd       <total+2
                    subd      <free+2
                    ldx       #0
pc3                 cmpd      ,s
                    blo       pc4
                    subd      ,s
                    leax      1,x
                    bra       pc3
pc4                 cmpd      #0
                    beq       pc5
                    leax      1,x
pc5                 leas      2,s
                    tfr       x,d
                    rts
pc0                 ldd       #0
                    rts

                    emod
eom                 equ       *
                    end
