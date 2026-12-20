* err.asm: messages on the standard error

perr                pshs      x
                    bsr       eb.start
                    leax      ,x
                    beq       perr1
                    bsr       eb.str
                    bsr       eb.colon
perr1               bsr       eb.err
                    bsr       eb.end
                    puls      x,pc

eb.start            pshs      a,x
                    clr       <ebn
                    leax      name,pcr
eb.st1              lda       ,x+
                    bmi       eb.st2
                    bsr       eb.chr
                    bra       eb.st1
eb.st2              anda      #$7F
                    bsr       eb.chr
                    bsr       eb.colon
                    puls      a,x,pc

eb.colon            pshs      a
                    lda       #':
                    bsr       eb.chr
                    lda       #C$SPAC
                    bsr       eb.chr
                    puls      a,pc

eb.str              pshs      a,x
eb.str1             lda       ,x+
                    beq       eb.str9
                    bsr       eb.chr
                    bra       eb.str1
eb.str9             puls      a,x,pc

eb.chr              pshs      b,x
                    ldb       <ebn
                    cmpb      #EBSZ-1
                    bhs       eb.chr9
                    leax      errbuf,u
                    abx
                    sta       ,x
                    inc       <ebn
eb.chr9             puls      b,x,pc

eb.err              pshs      d,x
                    leax      eb.errt,pcr
                    bsr       eb.str
                    lda       #'0-1
eb.err1             inca
                    subb      #100
                    bcc       eb.err1
                    addb      #100
                    bsr       eb.chr
                    lda       #'0-1
eb.err2             inca
                    subb      #10
                    bcc       eb.err2
                    addb      #10+'0
                    bsr       eb.chr
                    tfr       b,a
                    bsr       eb.chr
                    puls      d,x,pc

eb.end              pshs      d,x,y
                    ldb       <ebn
                    incb
                    clra
                    tfr       d,y
                    lbsr      flush
                    leax      errbuf,u
                    lda       #STDERR
                    lbsr      wreol
                    clr       <ebn
                    puls      d,x,y,pc

eb.errt             fcn       "error "
