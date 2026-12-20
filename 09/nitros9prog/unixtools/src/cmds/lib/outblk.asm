* outblk.asm: write the Y bytes at X to the standard output as they are
* (to a terminal: by putc)

putblk              pshs      d,x,y
                    lbsr      outtyp
                    beq       pb1
                    lbsr      flush
                    lda       #STDOUT
                    os9       I$Write
                    bcc       pb9
                    os9       F$Exit
pb1                 cmpy      #0
                    beq       pb9
                    lda       ,x+
                    lbsr      putc
                    leay      -1,y
                    bra       pb1
pb9                 puls      d,x,y,pc
