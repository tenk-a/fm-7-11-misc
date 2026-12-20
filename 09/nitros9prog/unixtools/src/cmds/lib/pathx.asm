* pathx.asm: path name helpers (ln, mv, cp)

fixcopy             pshs      y
                    leay      pathbuf,u
                    lbsr      fixpath
                    ldy       ,s
                    bsr       strcpy
                    leax      ,y
                    puls      y,pc

strcpy              pshs      a,x,y
strc1               lda       ,x+
                    sta       ,y+
                    bne       strc1
                    puls      a,x,y,pc

opendir             pshs      x
                    os9       I$Open
                    puls      x,pc

joinp               pshs      d,x,y
                    ldy       ,s
jp1                 lda       ,x+
                    sta       ,y+
                    bne       jp1
                    lda       #'/
                    sta       -1,y
                    ldx       4,s
jp2                 lda       ,x+
                    sta       ,y+
                    bne       jp2
                    puls      d,x,y,pc

samedev             pshs      a,x,y
sd1                 lda       ,x+
                    cmpa      ,y+
                    bne       sd.err
                    tsta
                    bpl       sd1
                    andcc     #^Carry
                    puls      a,x,y,pc
sd.err              ldb       #E$IllArg
                    orcc      #Carry
                    puls      a,x,y,pc
