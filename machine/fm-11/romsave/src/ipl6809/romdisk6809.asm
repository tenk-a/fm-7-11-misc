* romdisk6809 - FM-11 6809 boot track: saves boot ROM and sub ROM to the disk
                    ifndef    SUB_LBA
SUB_LBA             equ       21
                    endc
                    ifndef    BOOT_LBA
BOOT_LBA            equ       101
                    endc

                    include   stage1.inc
                    org       STAGE2
stg2                lds       #STACK
                    ldu       #FDC2HD
                    ldx       #merase
                    lbsr      puts
                    ldx       #mtitle
                    lbsr      puts
                    ldx       #mboot
                    lbsr      puts
                    orcc      #$50
                    clr       >ROMSW
                    ldx       #$5000
                    ldy       #ROMBUF
gb1                 ldd       ,x++
                    std       ,y++
                    cmpx      #$6000
                    bne       gb1
                    lda       #1
                    sta       >ROMSW
                    ldd       #BOOT_LBA
                    std       <vLba
                    ldx       #ROMBUF
                    lda       #16
                    sta       <vLeft
gb2                 ldd       <vLba
                    lbsr      wrsec
                    bcs       wrfail
                    ldd       <vLba
                    addd      #1
                    std       <vLba
                    dec       <vLeft
                    bne       gb2
                    ldx       #msub
                    lbsr      puts
                    ldd       #$B000
                    std       <vSrc
                    ldd       #SUB_LBA
                    std       <vLba
                    lda       #80
                    sta       <vLeft
sb1                 ldx       #SECBUF
                    lda       #4
                    sta       <vN
sb2                 lbsr      subget
                    bcs       subfail
                    ldd       <vSrc
                    addd      #64
                    std       <vSrc
                    dec       <vN
                    bne       sb2
                    ldx       #SECBUF
                    ldd       <vLba
                    lbsr      wrsec
                    bcs       wrfail
                    ldd       <vLba
                    addd      #1
                    std       <vLba
                    ldx       #mdot
                    lbsr      puts
                    dec       <vLeft
                    bne       sb1
                    ldx       #mdone
                    lbsr      puts
                    clr       F.Drv,u
stop                bra       stop
wrfail              ldx       #mwr
                    bra       fail
subfail             ldx       #msubf
fail                lbsr      puts
                    clr       F.Drv,u
                    bra       stop

wrsec               stx       <vBuf
                    clr       <vCyl
w1                  cmpb      #26
                    blo       w2
                    subb      #26
                    inc       <vCyl
                    bra       w1
w2                  incb
                    stb       <vR
                    inc       <vCyl
                    lda       <vCyl
                    tfr       a,b
                    andb      #1
                    orb       #$40
                    stb       <vSide
                    lsra
                    sta       <vCyl
                    lda       #TRIES
                    sta       <vTry
w3                  lda       F.Trk,u
                    cmpa      <vCyl
                    beq       w4
                    ldb       <vCyl
                    stb       F.Dat,u
                    lda       #C.Seek
                    lbsr      cmd1
                    anda      #$98
                    bne       w8
w4                  ldx       <vBuf
                    stx       >DMAADR1
                    ldd       #256
                    std       >DMACNT1
                    clr       >DMABNK1
                    lda       #5
                    sta       >DMAMD1
                    lda       <vSide
                    sta       F.Side,u
                    lda       <vR
                    sta       F.Sec,u
                    lda       #C.Write
                    sta       F.Cmd,u
                    lbsr      dly
                    ldb       #8
w5                  ldy       #0
w6                  lda       F.Cmd,u
                    bita      #1
                    beq       w7
                    leay      -1,y
                    bne       w6
                    decb
                    bne       w5
                    lda       #C.Frc
                    sta       F.Cmd,u
                    lbsr      dly
                    lda       F.Cmd,u
                    lda       #$80
w7                  tfr       a,b
                    lda       >DMAMD1
                    clr       >DMAMD1
                    bita      #$80
                    bne       w7a
                    orb       #4
w7a                 andb      #$FC
                    beq       w9
w8                  dec       <vTry
                    beq       w10
                    lbsr      rcal
                    bra       w3
w9                  ldx       <vBuf
                    leax      256,x
                    andcc     #$FE
                    rts
w10                 orcc      #1
                    rts

                    include   sub.inc

subget              pshs      x
                    bsr       subhalt
                    bcs       sg9
                    ldy       #SHRAM
                    clr       ,y+
                    clr       ,y+
                    ldx       #cmdtab
                    ldb       #cmdlen
sg1                 lda       ,x+
                    sta       ,y+
                    decb
                    bne       sg1
                    ldd       <vSrc
                    std       >SHRAM+12
                    clr       >SUBCTL
                    bsr       subhalt
                    bcs       sg9
                    ldx       #CHUNK
                    ldy       ,s
                    ldb       #64
sg2                 lda       ,x+
                    sta       ,y+
                    decb
                    bne       sg2
                    lda       #$80
                    sta       >SHRAM
                    lda       #3
                    sta       >SHRAM+2
                    clr       >SHRAM+3
                    clr       >SUBCTL
                    sty       ,s
                    andcc     #$FE
sg9                 puls      x
                    rts

cmdtab              fcb       $3F
                    fcc       "YAMAUCHI"
                    fcb       $91
                    fdb       $B000,$9FC0,$0040
                    fcb       $90
cmdend              equ       *
cmdlen              equ       cmdend-cmdtab

merase              fcb       3,2,0,7
mtitle              fcb       mtite-mtitle-1
                    fcb       3,mtite-mtitle-3
                    fcc       "FM-11 ROM SAVER (6809)"
                    fcb       13,10
mtite               equ       *
mboot               fcb       mboote-mboot-1
                    fcb       3,mboote-mboot-3
                    fcc       "SAVING BOOT ROM"
                    fcb       13,10
mboote              equ       *
msub                fcb       msube-msub-1
                    fcb       3,msube-msub-3
                    fcc       "SAVING SUB ROM (1-2 MIN)"
                    fcb       13,10
msube               equ       *
mdot                fcb       3,3,1
                    fcc       "."
mdone               fcb       mdonee-mdone-1
                    fcb       3,mdonee-mdone-3
                    fcc       "DONE. TURN OFF THE POWER."
                    fcb       13,10
mdonee              equ       *
mwr                 fcb       mwre-mwr-1
                    fcb       3,mwre-mwr-3
                    fcc       "DISK WRITE ERROR"
                    fcb       13,10
mwre                equ       *
msubf               fcb       msubfe-msubf-1
                    fcb       3,msubfe-msubf-3
                    fcc       "SUB CPU DOES NOT ANSWER"
                    fcb       13,10
msubfe              equ       *

                    assert    *<=$1100,"the program is larger than the boot track"
                    end
