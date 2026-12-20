* env.asm: the environment given by sh (after the command line)

getenv              pshs      d,y
                    ldy       <envp
                    beq       ge.no
ge1                 tst       ,y
                    beq       ge.no
                    pshs      x,y
ge2                 lda       ,x+
                    beq       ge3
                    cmpa      ,y+
                    beq       ge2
                    bra       ge4
ge3                 lda       ,y+
                    cmpa      #'=
                    bne       ge4
                    leas      4,s
                    leax      ,y
                    andcc     #^Carry
                    puls      d,y,pc
ge4                 puls      x,y
ge5                 tst       ,y+
                    bne       ge5
                    bra       ge1
ge.no               orcc      #Carry
                    puls      d,y,pc
