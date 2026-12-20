* crt.asm: command startup and exit

start               pshs      u
                    tfr       x,d
                    subd      ,s++
crt.clr             subd      #1
                    clr       d,u
                    cmpd      #0
                    bne       crt.clr
                    sty       <pend
                    leay      ,x
crt.arg             cmpx      <pend
                    bhs       crt.done
                    lda       ,x
                    bsr       crt.eol
                    beq       crt.end
                    cmpa      #C$SPAC
                    beq       crt.skip
                    cmpa      #9
                    bne       crt.new
crt.skip            leax      1,x
                    bra       crt.arg
crt.new             ldb       <argc
                    cmpb      #ARGMAX
                    bhs       crt.many
                    pshs      x
                    leax      argv,u
                    aslb
                    abx
                    sty       ,x
                    puls      x
                    inc       <argc
crt.copy            clrb
crt.ch              cmpx      <pend
                    bhs       crt.aend
                    lda       ,x+
                    bsr       crt.eol
                    beq       crt.back
                    tstb
                    bne       crt.inq
                    cmpa      #C$SPAC
                    beq       crt.aend
                    cmpa      #9
                    beq       crt.aend
                    cmpa      #''
                    beq       crt.open
                    cmpa      #'"
                    beq       crt.open
                    cmpa      #'\
                    bne       crt.put
                    bsr       crt.next
                    bra       crt.put
crt.open            tfr       a,b
                    bra       crt.ch
crt.inq             pshs      b
                    cmpa      ,s+
                    bne       crt.inq2
                    clrb
                    bra       crt.ch
crt.inq2            cmpb      #'"
                    bne       crt.put
                    cmpa      #'\
                    bne       crt.put
                    lda       ,x
                    cmpa      #'\
                    beq       crt.esc
                    cmpa      #'"
                    beq       crt.esc
                    cmpa      #'$
                    beq       crt.esc
                    lda       #'\
                    bra       crt.put
crt.esc             leax      1,x
crt.put             sta       ,y+
                    bra       crt.ch
crt.back            leax      -1,x
crt.aend            clr       ,y+
                    bra       crt.arg
crt.many            inc       <argov
                    bra       crt.copy
crt.end             leax      1,x
                    cmpx      <pend
                    bhs       crt.done
                    tst       ,x
                    beq       crt.done
                    stx       <envp
crt.done            tst       <argov
                    bne       crt.err
                    ldb       <argc
                    leax      argv,u
                    aslb
                    abx
                    clr       ,x
                    clr       1,x
                    lbsr      main

exit                pshs      b
                    lbsr      flush
                    puls      b
                    os9       F$Exit

crt.err             leas      -32,s
                    leay      ,s
                    leax      name,pcr
crt.err1            lda       ,x+
                    tfr       a,b
                    anda      #$7F
                    sta       ,y+
                    tstb
                    bpl       crt.err1
                    leax      crt.e187,pcr
crt.err2            lda       ,x+
                    sta       ,y+
                    cmpa      #NL
                    bne       crt.err2
                    leax      ,s
                    pshs      x
                    tfr       y,d
                    subd      ,s++
                    tfr       d,y
                    lda       #STDERR
                    lbsr      wreol
                    ldb       #EXIT_FAIL
                    bra       exit
crt.e187            fcc       ": error 187"
                    fcb       NL

crt.next            cmpx      <pend
                    bhs       crt.next9
                    pshs      a
                    lda       ,x
                    bsr       crt.eol
                    puls      a
                    beq       crt.next9
                    lda       ,x+
crt.next9           rts

crt.eol             tsta
                    beq       crt.eol9
                    cmpa      #C$CR
                    beq       crt.eol9
                    cmpa      #C$LF
crt.eol9            rts
