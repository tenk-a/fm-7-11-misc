STACK               equ       $0400
STAGE2              equ       $0600
VARS                equ       $1800
SECBUF              equ       $2000
ROMBUF              equ       $3000
TRIES               equ       5

ROMSW               equ       $FD93
IRQMSK              equ       $FD02
DMAMD0              equ       $FD50
DMAMD1              equ       $FD51
DMAMD2              equ       $FD52
DMAADR1             equ       $FD44
DMACNT1             equ       $FD46
DMABNK1             equ       $FD95
SUBCTL              equ       $FD05
SHRAM               equ       $FC80
CHUNK               equ       $FCC0
BOOTK               equ       $FFEA
FDC2HD              equ       $FD30
F.Cmd               equ       0
F.Trk               equ       1
F.Sec               equ       2
F.Dat               equ       3
F.Side              equ       4
F.Drv               equ       5
C.Rest              equ       $00
C.Seek              equ       $10
C.Read              equ       $80
C.Write             equ       $A0
C.Frc               equ       $D0

vR                  equ       VARS+0
vTry                equ       VARS+1
vDrv                equ       VARS+2
vSide               equ       VARS+3
vCyl                equ       VARS+4
vBuf                equ       VARS+5
vSrc                equ       VARS+7
vLba                equ       VARS+9
vLeft               equ       VARS+11
vN                  equ       VARS+12

                    org       $0400
start               orcc      #$50
                    lds       #STACK
                    lda       #1
                    sta       >ROMSW
                    clr       >IRQMSK
                    clr       >DMAMD0
                    clr       >DMAMD1
                    clr       >DMAMD2
                    lda       #VARS>>8
                    tfr       a,dp
                    setdp     VARS>>8
                    ldu       #FDC2HD
                    ldb       >BOOTK
                    andb      #3
                    stb       <vDrv
                    stb       F.Drv,u
                    lda       #C.Rest
                    bsr       cmd1
                    clr       F.Side,u
                    ldx       #STAGE2
                    lda       #5
                    sta       <vR
st1                 lda       <vR
                    sta       F.Sec,u
                    bsr       rdsec
                    bne       halt
                    inc       <vR
                    lda       <vR
                    cmpa      #27
                    blo       st1
                    jmp       stg2
halt                bra       halt

cmd1                sta       F.Cmd,u
                    bsr       dly
c1                  lda       F.Cmd,u
                    bita      #1
                    bne       c1
                    rts

dly                 lda       #20
dly1                deca
                    bne       dly1
                    rts

rcal                lda       F.Trk,u
                    pshs      a
                    lda       #C.Rest
                    bsr       cmd1
                    puls      a
                    tsta
                    beq       rc9
                    sta       F.Dat,u
                    lda       #C.Seek
                    bsr       cmd1
rc9                 rts

rdsec               pshs      x
                    lda       #TRIES
                    sta       <vTry
rs0                 ldx       ,s
                    lda       #C.Read
                    sta       F.Cmd,u
                    bsr       dly
rs1                 clrb
rs2                 lda       F.Cmd,u
                    bita      #2
                    bne       rs3
                    bita      #1
                    bne       rs1
                    incb
                    cmpb      #2
                    blo       rs2
                    anda      #$9C
                    beq       rs9
                    dec       <vTry
                    beq       rs9
                    bsr       rcal
                    bra       rs0
rs9                 leas      2,s
                    tsta
                    rts
rs3                 ldb       F.Dat,u
                    stb       ,x+
                    bra       rs1

                    assert    *<=STAGE2,"stage 1 is larger than 512 bytes"
