* tkkfep: small kana-kanji FEP for NitrOS-9 (a console driver with the SS.Kk* calls)
                    nam       tkkfep
                    ttl       tiny kana-kanji FEP

                    ifp1
                    use       defsfile
                    endc
                    use       tkkdat.inc

SS.KkOn             equ       $D8
SS.KkGet            equ       $D9
SS.KkPut            equ       $DA
SS.KkOut            equ       $DB

KK_ENTER            equ       $100
KK_BS               equ       $101
KK_ESC              equ       $102
KK_LEFT             equ       $103
KK_RIGHT            equ       $104
KK_UP               equ       $105
KK_DOWN             equ       $106
KK_TAB              equ       $107
KK_F6               equ       $108

KfSig               equ       128
KfWin               equ       40
KfCols              equ       80
KfChunk             equ       200
KfWait              equ       100
KfNap               equ       30
KfStack             equ       160
KfIdx               equ       80

tylg                set       Prgrm+Objct
atrv                set       ReEnt+rev
rev                 set       $00
edition             set       1

                    mod       eom,name,tylg,atrv,start,size

                    org       0
kf_base             rmb       2
kf_core             rmb       2
kf_path             rmb       1
kf_on               rmb       1
kf_ff               rmb       1
kf_dirty            rmb       1
kf_drawn            rmb       1
kf_quit             rmb       1
kf_tpath            rmb       1
kf_pw               rmb       2
kf_pc               rmb       2
kf_ws               rmb       2
kf_ww               rmb       2
kf_av               rmb       2
kf_raw              rmb       1
kf_pf               rmb       1
kf_ekey             rmb       2
kf_res              rmb       2
kf_tmp              rmb       2
kf_ctag             rmb       2
kf_kn               rmb       1
kf_ki               rmb       1
kf_wait             rmb       1
kf_cnt              rmb       1
kf_ai               rmb       1
kf_kv               rmb       KV_SIZE
kf_kbuf             rmb       32
kf_sbuf             rmb       256
kf_idx              rmb       KfIdx
                    rmb       KfStack
size                equ       .

name                fcs       /tkkfep/
                    fcb       edition

start               stu       <kf_base
                    leas      size,u
                    leay      kf_kv,u
                    sty       <kf_core
                    clr       <kf_on
                    clr       <kf_ff
                    clr       <kf_dirty
                    clr       <kf_drawn
                    pshs      x
                    clra
                    ldb       #SS.DevNm
                    leax      kf_sbuf+1,u
                    os9       I$GetStt
                    lbcs      kfexit
kfa7                lda       ,x+
                    bpl       kfa7
                    anda      #$7F
                    sta       -1,x
                    lda       #C$CR
                    sta       ,x
                    lda       #'/
                    sta       kf_sbuf,u
                    leax      kf_sbuf,u
                    lda       #UPDAT.
                    os9       I$Open
                    lbcs      kfexit
                    sta       <kf_tpath
                    puls      x
kfa1                lda       ,x+
                    cmpa      #C$SPAC
                    beq       kfa1
                    cmpa      #'-
                    bne       kfa2
                    lda       ,x+
                    anda      #$DF
                    cmpa      #'O
                    lbne      kfusage
                    inc       <kf_on
                    bra       kfa1
kfa2                leax      -1,x
                    cmpa      #C$CR
                    lbeq      kfusage
                    lda       #READ.
                    os9       I$Open
                    lbcs      kfexit
                    sta       <kf_path
                    leax      kf_sbuf,u
                    ldy       #256
                    os9       I$Read
                    lbcs      kfexit
                    ldd       ,x
                    cmpd      #$544B
                    lbne      kfbad
                    ldd       2,x
                    cmpd      #$4B31
                    lbne      kfbad
                    ldy       <kf_core
                    ldd       4,x
                    lbeq      kfbad
                    std       KV_nblk,y
                    ldb       7,x
                    lbeq      kfbad
                    stb       KV_nidx,y
                    lslb
                    lslb
                    stb       <kf_cnt
                    leay      kf_idx,u
                    cmpb      #KfIdx
                    bls       kfa4
                    clra
                    addd      #size
                    os9       F$Mem
                    lbcs      kfexit
                    leay      size,u
kfa4                ldx       <kf_core
                    sty       KV_top,x
                    leax      kf_sbuf+64,u
                    ldb       <kf_cnt
kfa3                lda       ,x+
                    sta       ,y+
                    decb
                    bne       kfa3
                    ldd       #$FFFF
                    std       <kf_ctag
                    ldu       <kf_core
                    leax      kfhook,pcr
                    stx       KV_sec,u
                    lbsr      kk_core
                    ldu       <kf_base
                    clr       <kf_quit
                    leax      kficpt,pcr
                    os9       F$Icpt
                    lda       <kf_tpath
                    ldb       #SS.KkOn
                    ldx       #1
                    ldy       #KfSig
                    os9       I$GetStt
                    lbcs      kfexit
kfmain              tst       <kf_quit
                    bne       kfend
                    lda       <kf_tpath
                    ldb       #SS.KkGet
                    leax      kf_kbuf,u
                    ldy       #32
                    os9       I$GetStt
                    bcc       kfm0
                    cmpb      #KfSig
                    beq       kfmain
                    bra       kfoff
kfm0                tfr       y,d
                    stb       <kf_kn
                    beq       kfidle
                    clr       <kf_ki
kfm1                ldb       <kf_ki
                    cmpb      <kf_kn
                    bhs       kfmain
                    leax      kf_kbuf,u
                    lda       b,x
                    incb
                    stb       <kf_ki
                    lbsr      kfkey
                    ldu       <kf_base
                    bra       kfm1
kfidle              tst       <kf_dirty
                    beq       kfi1
                    clr       <kf_dirty
                    lbsr      kfshow
                    ldu       <kf_base
kfi1                ldx       #KfNap
                    os9       F$Sleep
                    bra       kfmain

kfend               lbsr      kferase
                    clrb
kfoff               pshs      b
                    lda       <kf_tpath
                    ldb       #SS.KkOn
                    ldx       #0
                    os9       I$GetStt
                    puls      b
                    bra       kfexit
kfusage             ldb       #E$BPNam
                    bra       kfexit
kfbad               ldb       #E$BMID
kfexit              os9       F$Exit

kficpt              cmpb      #KfSig
                    beq       kfc0
                    cmpb      #S$Wake
                    beq       kfc0
                    stb       kf_quit,u
kfc0                rti

kfhook              cmpd      <kf_ctag
                    beq       kfh9
                    std       <kf_tmp
                    ldx       #$FFFF
                    stx       <kf_ctag
                    pshs      u
                    tfr       b,a
                    clrb
                    tfr       d,u
                    ldb       <kf_tmp
                    clra
                    tfr       d,x
                    lda       <kf_path
                    os9       I$Seek
                    puls      u
                    bcs       kfh8
                    leax      kf_sbuf-kf_kv,u
                    ldy       #256
                    lda       <kf_path
                    os9       I$Read
                    bcs       kfh8
                    ldd       <kf_tmp
                    std       <kf_ctag
kfh9                leax      kf_sbuf-kf_kv,u
                    andcc     #^Carry
kfh8                rts

kfkey               sta       <kf_raw
                    tst       <kf_ff
                    beq       kfk2
                    clr       <kf_ff
                    ldb       #$FF
                    stb       <kf_raw
                    sta       <kf_pf
                    cmpa      #$0A
                    bne       kfk1
                    lbsr      kfbusy
                    bne       kfk1
                    lda       <kf_on
                    eora      #1
                    sta       <kf_on
                    rts
kfk1                tst       <kf_on
                    lbeq      kfpass
                    lda       <kf_pf
                    cmpa      #$06
                    blo       kfk11
                    cmpa      #$0A
                    bhi       kfk11
                    suba      #$06
                    tfr       a,b
                    clra
                    addd      #KK_F6
                    bra       kfk3
kfk11               lbsr      kfbusy
                    lbeq      kfpass
                    rts
kfk2                cmpa      #$FF
                    bne       kfk21
                    inc       <kf_ff
                    rts
kfk21               tst       <kf_on
                    lbeq      kfpass
                    lbsr      kfmap
kfk3                std       <kf_ekey
                    lbsr      kfbusy
                    bne       kfk4
                    ldd       <kf_ekey
                    cmpd      #$21
                    blo       kfk31
                    cmpd      #$7E
                    bls       kfk4
                    cmpd      #$A1
                    blo       kfk31
                    cmpd      #$DF
                    bls       kfk4
kfk31               lbra      kfpass
kfk4                ldd       <kf_ekey
                    cmpd      #$FFFF
                    beq       kfk9
                    ldu       <kf_core
                    lbsr      kk_core+3
                    std       <kf_res
                    inc       <kf_dirty
                    ldu       <kf_core
                    ldy       KV_nout,u
                    beq       kfk5
                    leax      KV_out,u
                    lbsr      kfput
                    ldu       <kf_core
                    ldd       #0
                    std       KV_nout,u
kfk5                ldd       <kf_res
                    bne       kfk9
                    ldd       <kf_ekey
                    tsta
                    beq       kfpass
kfk9                rts

kfpass              lda       <kf_raw
                    beq       kfp9
                    cmpa      #$7F
                    bne       kfp1
                    lda       #C$BSP
                    sta       <kf_raw
kfp1                ldx       <kf_base
                    leax      kf_raw,x
                    ldy       #1
                    cmpa      #$FF
                    bne       kfp2
                    leay      1,y
kfp2                equ       *
                    lbra      kfput
kfp9                rts

kfmap               clra
                    ldb       <kf_raw
                    cmpb      #C$CR
                    beq       kfm_cr
                    cmpb      #C$BSP
                    beq       kfm_bs
                    cmpb      #$7F
                    beq       kfm_bs
                    cmpb      #$1B
                    beq       kfm_es
                    cmpb      #9
                    beq       kfm_tb
                    cmpb      #$1C
                    beq       kfm_rt
                    cmpb      #$1D
                    beq       kfm_lf
                    cmpb      #$1E
                    beq       kfm_up
                    cmpb      #$1F
                    beq       kfm_dn
                    cmpb      #$20
                    blo       kfm_no
                    cmpb      #$7E
                    bls       kfm_r
                    cmpb      #$A1
                    blo       kfm_no
                    cmpb      #$DF
                    bls       kfm_r
kfm_no              ldd       #$FFFF
kfm_r               rts
kfm_cr              ldd       #KK_ENTER
                    rts
kfm_bs              ldd       #KK_BS
                    rts
kfm_es              ldd       #KK_ESC
                    rts
kfm_tb              ldd       #KK_TAB
                    rts
kfm_rt              ldd       #KK_RIGHT
                    rts
kfm_lf              ldd       #KK_LEFT
                    rts
kfm_up              ldd       #KK_UP
                    rts
kfm_dn              ldd       #KK_DOWN
                    rts

kfbusy              ldu       <kf_core
                    lbsr      kk_core+6
                    pshs      cc
                    ldu       <kf_base
                    puls      cc,pc

kfput               pshs      x,y
                    lbsr      kferase
                    puls      x,y
                    lda       <kf_tpath
                    ldb       #SS.KkPut
                    os9       I$GetStt
                    lda       #KfWait
                    sta       <kf_wait
kfu1                lda       <kf_tpath
                    ldb       #SS.Ready
                    os9       I$GetStt
                    bcs       kfu9
                    ldx       #1
                    os9       F$Sleep
                    dec       <kf_wait
                    bne       kfu1
kfu9                rts

kfshow              lbsr      kfbusy
                    lbne      kfdraw
kferase             tst       <kf_drawn
                    beq       kfe9
                    clr       <kf_drawn
                    ldu       <kf_base
                    leax      kf_sbuf,u
                    ldd       <kf_pc
                    lbsr      kfbsn
                    ldd       #$1107
                    std       ,x++
                    ldd       <kf_pw
                    lda       #C$SPAC
                    lbsr      kfrepb
                    ldd       <kf_pw
                    lbsr      kfbsn
                    ldd       #0
                    std       <kf_pw
                    std       <kf_pc
                    lbra      kfsend
kfe9                rts

kfdraw              tst       <kf_drawn
                    bne       kfd1
                    inc       <kf_drawn
                    ldd       #0
                    std       <kf_pw
                    std       <kf_pc
                    std       <kf_av
                    lda       <kf_tpath
                    ldb       #SS.KkOut
                    ldy       #0
                    os9       I$GetStt
                    bcs       kfd0
                    cmpa      #KfCols
                    bhs       kfd0
                    nega
                    adda      #KfCols-1
                    sta       <kf_av+1
                    bra       kfd1
kfd0                ldb       #KfWin
                    stb       <kf_av+1
kfd1                ldu       <kf_core
                    lbsr      kk_core+9
                    ldd       KV_dn,u
                    subd      <kf_av
                    bls       kfd2
                    cmpd      KV_dcur,u
                    bls       kfd3
                    ldd       KV_dcur,u
                    bra       kfd3
kfd2                ldd       #0
kfd3                std       <kf_tmp
                    leax      KV_dtxt,u
                    ldy       #0
kfd4                cmpy      <kf_tmp
                    bhs       kfd5
                    lbsr      kfclen
                    bra       kfd4
kfd5                sty       <kf_ws
kfd6                cmpy      KV_dn,u
                    bhs       kfd7
                    pshs      x,y
                    lbsr      kfclen
                    tfr       y,d
                    subd      <kf_ws
                    cmpd      <kf_av
                    bhi       kfd61
                    leas      4,s
                    bra       kfd6
kfd61               puls      x,y
kfd7                tfr       y,d
                    subd      <kf_ws
                    std       <kf_ww
                    stb       <kf_cnt
                    ldx       <kf_base
                    leax      kf_sbuf,x
                    ldd       <kf_pc
                    lbsr      kfbsn
                    leay      KV_dtxt,u
                    ldd       <kf_ws
                    stb       <kf_ai
                    leay      d,y
                    lda       #$FF
                    sta       <kf_tmp
kfd8                tst       <kf_cnt
                    beq       kfd9
                    clra
                    ldb       <kf_ai
                    inc       <kf_ai
                    cmpb      KV_dsep,u
                    bhs       kft4
                    lda       #2
kft4                equ       *
                    cmpa      <kf_tmp
                    beq       kfd81
                    sta       <kf_tmp
                    pshs      y
                    leay      kffmattr,pcr
                    ldb       a,y
                    puls      y
                    lda       #$11
                    std       ,x++
kfd81               lda       ,y+
                    sta       ,x+
                    dec       <kf_cnt
                    bra       kfd8
kfd9                ldd       #$1107
                    std       ,x++
                    ldd       <kf_pw
                    subd      <kf_ww
                    bls       kfd10
                    lda       #C$SPAC
                    bsr       kfrepb
                    ldd       <kf_pw
                    bra       kfd11
kfd10               ldd       <kf_ww
kfd11               std       <kf_tmp
                    ldd       KV_dcur,u
                    subd      <kf_ws
                    std       <kf_pc
                    ldd       <kf_tmp
                    subd      <kf_pc
                    lbsr      kfbsn
                    ldd       <kf_ww
                    std       <kf_pw
                    lbra      kfsend

kfrepb              tstb
                    beq       kfr9
kfr1                sta       ,x+
                    decb
                    bne       kfr1
kfr9                rts

kfbsn               tstb
                    beq       kfb9
                    lda       #C$BSP
kfb1                sta       ,x+
                    decb
                    bne       kfb1
kfb9                rts

kfclen              lda       ,x+
                    leay      1,y
                    cmpa      #$81
                    blo       kfc9
                    cmpa      #$9F
                    bls       kfc2
                    cmpa      #$E0
                    blo       kfc9
                    cmpa      #$FC
                    bhi       kfc9
kfc2                leax      1,x
                    leay      1,y
kfc9                rts

kfsend              ldu       <kf_base
                    ldd       #$FFFF
                    std       <kf_ctag
                    tfr       x,d
                    leax      kf_sbuf,u
                    pshs      x
                    subd      ,s++
                    std       <kf_tmp
kfs1                ldd       <kf_tmp
                    beq       kfs9
                    cmpd      #KfChunk
                    bls       kfs2
                    ldd       #KfChunk
kfs2                tfr       d,y
                    pshs      d,x
                    lda       <kf_tpath
                    ldb       #SS.KkOut
                    os9       I$GetStt
                    puls      d,x
                    leax      d,x
                    pshs      d
                    ldd       <kf_tmp
                    subd      ,s++
                    std       <kf_tmp
                    bra       kfs1
kfs9                rts

kffmattr            fcb       $05,$06,$0F

kk_core             includebin tkk.bin

                    emod
eom                 equ       *
                    end
