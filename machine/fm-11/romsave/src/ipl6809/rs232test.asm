* rs232test - FM-11 6809 boot track: RS-232C ch0 receive/send tester
                    include   stage1.inc

USARTD              equ       $FD06
USARTC              equ       $FD07
RXBUF               equ       $4000
RXMAX               equ       $0800
rN                  equ       VARS+16
rSum                equ       VARS+18
rIdle               equ       VARS+20
rErr                equ       VARS+22
hbuf                equ       VARS+32

                    org       STAGE2
stg2                lds       #STACK
                    ldx       #merase
                    lbsr      puts
                    ldx       #mtitle
                    lbsr      puts
                    lbsr      uinit
                    ldx       #mtxt
                    lbsr      utxs
                    ldx       #mwait
                    lbsr      puts
main                lbsr      rxburst
                    lbsr      report
                    bra       main

uinit               clr       >USARTC
                    clr       >USARTC
                    clr       >USARTC
                    lda       #$40
                    sta       >USARTC
                    lda       #$4E
                    sta       >USARTC
                    lda       #$37
                    sta       >USARTC
                    lda       >USARTD
                    rts

utx                 pshs      b,x
                    ldx       #0
utx1                ldb       >USARTC
                    bitb      #1
                    bne       utx2
                    leax      -1,x
                    bne       utx1
                    bra       utx3
utx2                sta       >USARTD
utx3                puls      b,x,pc

utxs                lda       ,x+
                    beq       utxs9
                    bsr       utx
                    bra       utxs
utxs9               rts

rxburst             ldd       #0
                    std       <rN
                    std       <rSum
                    std       <rIdle
                    clr       <rErr
rb0                 lda       >USARTC
                    bita      #2
                    beq       rb0
                    ldx       #RXBUF
rb1                 lda       >USARTC
                    tfr       a,b
                    andb      #$38
                    orb       <rErr
                    stb       <rErr
                    bita      #2
                    beq       rb3
                    lda       >USARTD
                    ldy       <rN
                    cmpy      #RXMAX
                    bhs       rb2
                    sta       ,x+
rb2                 tfr       a,b
                    clra
                    addd      <rSum
                    std       <rSum
                    ldd       <rN
                    addd      #1
                    std       <rN
                    ldd       #0
                    std       <rIdle
                    bra       rb1
rb3                 ldd       <rIdle
                    addd      #1
                    std       <rIdle
                    bne       rb1
                    lda       #$37
                    sta       >USARTC
                    rts

report              ldy       #hbuf+3
                    lda       #$52
                    sta       ,y+
                    lda       #$58
                    sta       ,y+
                    lda       #$20
                    sta       ,y+
                    ldd       <rN
                    bsr       hex16
                    lda       #$20
                    sta       ,y+
                    lda       #$53
                    sta       ,y+
                    ldd       <rSum
                    bsr       hex16
                    lda       #$20
                    sta       ,y+
                    lda       #$45
                    sta       ,y+
                    lda       <rErr
                    bsr       hex8
                    lda       #$20
                    sta       ,y+
                    lda       #$54
                    sta       ,y+
                    lda       >USARTC
                    bsr       hex8
                    lda       #$3A
                    sta       ,y+
                    ldx       #RXBUF
                    ldd       <rN
                    tsta
                    bne       rp1
                    cmpb      #8
                    bls       rp2
rp1                 ldb       #8
rp2                 lda       #$20
                    sta       ,y+
                    lda       ,x+
                    bsr       hex8
                    decb
                    bne       rp2
                    lda       #13
                    sta       ,y+
                    lda       #10
                    sta       ,y+
                    tfr       y,d
                    subd      #hbuf+3
                    stb       >hbuf+2
                    addb      #2
                    stb       >hbuf
                    lda       #3
                    sta       >hbuf+1
                    ldx       #hbuf+3
                    ldb       >hbuf+2
rt1                 lda       ,x+
                    lbsr      utx
                    decb
                    bne       rt1
                    ldx       #hbuf
                    lbsr      puts
                    rts

hex16               pshs      b
                    bsr       hex8
                    puls      a
hex8                pshs      a
                    lsra
                    lsra
                    lsra
                    lsra
                    bsr       hex4
                    puls      a
                    anda      #$0F
hex4                adda      #$30
                    cmpa      #$3A
                    blo       h4
                    adda      #7
h4                  sta       ,y+
                    rts

                    include   sub.inc

merase              fcb       3,2,0,7
mtitle              fcb       mtite-mtitle-1
                    fcb       3,mtite-mtitle-3
                    fcc       "FM-11 RS-232C TEST (ch0 8N1)"
                    fcb       13,10
mtite               equ       *
mwait               fcb       mwaite-mwait-1
                    fcb       3,mwaite-mwait-3
                    fcc       "SEND BYTES FROM THE HOST."
                    fcb       13,10
mwaite              equ       *
mtxt                fcc       "FM11 RS232 TEST READY"
                    fcb       13,10,0

                    assert    *<=$1100,"the program is larger than the boot track"
                    end
