* kkeng.asm: kkfep conversion engine for the 6809 (steps of tools/kkdic/src/kkeng.c)
* position independent, U = data area (kkdat.inc); entries +0 init +3 key +6 busy +9 disp
                    pragma    autobranchlength
                    include   kkdat.inc

K_U                 equ       $06
K_XTU               equ       $23
K_N                 equ       $53
K_CHO               equ       $54
K_VU                equ       $55
K_LAST              equ       $55
KT_KATA             equ       $7F
KT_RAW              equ       $7E
KS_VERB             equ       $01
KS_NOUN             equ       $02
KS_ONBIN            equ       $04
KS_VERBAL           equ       $08
WC_N                equ       0
WC_SX               equ       14
MAXY                equ       64
MAXSEG              equ       16
MAXC                equ       48
TXT                 equ       64
OUTSZ               equ       512
LRNSZ               equ       1024
DISP                equ       256
SGSZ                equ       68
SG_ST               equ       0
SG_LEN              equ       1
SG_SEL              equ       2
SG_NT               equ       3
SG_T                equ       4
C_SEG               equ       16
C_FUZ               equ       12
C_ONE               equ       8
C_CONJ              equ       1
C_HIRA              equ       1
C_BUILTIN           equ       2
C_UNK               equ       48
C_INF               equ       $FFFF
RM_NOUN             equ       0
RM_CONJ             equ       1
RM_ONBIN            equ       2
KK_ENTER            equ       $100
KK_BS               equ       $101
KK_ESC              equ       $102
KK_LEFT             equ       $103
KK_RIGHT            equ       $104
KK_UP               equ       $105
KK_DOWN             equ       $106
KK_TAB              equ       $107
KK_F6               equ       $108
KK_F7               equ       $109
KK_F8               equ       $10A
KK_F9               equ       $10B
KK_F10              equ       $10C

                    org       0
                    lbra      >kke_init
                    lbra      >kke_key
                    lbra      >kke_busy
                    lbra      >kke_disp

kke_init            leax      KV_nout,u
                    ldy       #KV_SIZE-KV_nout
                    clra
l@                  sta       ,x+
                    leay      -1,y
                    bne       l@
                    rts

kke_busy            clra
                    clrb
                    tst       KV_ny,u
                    bne       y@
                    tst       KV_nroma,u
                    beq       x@
y@                  incb
x@                  tstb
                    rts

is_kana             cmpa      #1
                    blo       n@
                    cmpa      #K_LAST
                    bhi       n@
                    andcc     #$FE
                    rts
n@                  orcc      #1
                    rts

cpyb                tstb
                    beq       x@
l@                  lda       ,x+
                    sta       ,y+
                    decb
                    bne       l@
x@                  rts

cmpn                tstb
                    beq       x@
l@                  lda       ,x+
                    cmpa      ,y+
                    bne       x@
                    decb
                    bne       l@
x@                  rts

zfill               ldx       #0
l@                  stx       ,y++
                    decb
                    bne       l@
                    rts

movf                std       KV_tmp,u
                    beq       x@
l@                  lda       ,x+
                    sta       ,y+
                    ldd       KV_tmp,u
                    subd      #1
                    std       KV_tmp,u
                    bne       l@
x@                  rts

movb                std       KV_tmp,u
                    beq       x@
l@                  lda       ,-x
                    sta       ,-y
                    ldd       KV_tmp,u
                    subd      #1
                    std       KV_tmp,u
                    bne       l@
x@                  rts

ct_ptr              lda       #64
                    mul
                    leax      KV_ct,u
                    leax      d,x
                    rts

seg_ptr             lda       #SGSZ
                    mul
                    leax      KV_seg,u
                    leax      d,x
                    rts

kcmp_m              lslb
                    rola
                    lslb
                    rola
                    addd      KV_idx,u
                    tfr       d,x
                    leay      df_key,u
                    ldb       #4
l@                  lda       ,x+
                    cmpa      ,y+
                    bne       x@
                    decb
                    bne       l@
x@                  rts

dic_find            stx       df_r,u
                    sta       df_n,u
                    clr       df_stop,u
                    leay      df_key,u
                    clrb
k@                  clra
                    cmpb      df_n,u
                    bhs       k1@
                    lda       b,x
k1@                 sta       b,y
                    incb
                    cmpb      #4
                    blo       k@
                    ldd       #0
                    std       df_lo,u
                    ldd       KV_nblk,u
                    std       df_hi,u
a@                  ldd       df_lo,u
                    cmpd      df_hi,u
                    bhs       ad@
                    addd      df_hi,u
                    lsra
                    rorb
                    std       df_m,u
                    lbsr      kcmp_m
                    bhs       a1@
                    ldd       df_m,u
                    addd      #1
                    std       df_lo,u
                    bra       a@
a1@                 ldd       df_m,u
                    std       df_hi,u
                    bra       a@
ad@                 std       df_k,u
                    ldd       KV_nblk,u
                    std       df_hi,u
b@                  ldd       df_lo,u
                    cmpd      df_hi,u
                    bhs       bd@
                    addd      df_hi,u
                    lsra
                    rorb
                    std       df_m,u
                    lbsr      kcmp_m
                    bhi       b1@
                    ldd       df_m,u
                    addd      #1
                    std       df_lo,u
                    bra       b@
b1@                 ldd       df_m,u
                    std       df_hi,u
                    bra       b@
bd@                 std       df_b,u
                    ldd       df_k,u
                    beq       kl@
                    subd      #1
                    std       df_k,u
kl@                 ldd       df_k,u
                    cmpd      df_b,u
                    blo       blk@
nf@                 orcc      #1
                    rts
blk@                jsr       [KV_blk,u]
                    bcs       nf@
                    leay      1024,x
                    sty       df_end,u
                    clr       df_mm,u
rec@                cmpx      df_end,u
                    lbhs      nb@
                    lda       ,x+
                    lbeq      nb@
                    tfr       a,b
                    lsra
                    lsra
                    lsra
                    lsra
                    andb      #15
                    sta       df_pre,u
                    leay      df_cur,u
                    leay      a,y
                    pshs      b
                    adda      ,s
                    sta       df_cl,u
                    puls      b
                    lbsr      cpyb
                    stx       df_p,u
                    ldb       df_pre,u
                    cmpb      #15
                    bhs       fu@
                    cmpb      df_mm,u
                    bhi       lt@
                    blo       ns@
                    bra       c1@
fu@                 clrb
c1@                 cmpb      df_cl,u
                    bhs       ce@
                    cmpb      df_n,u
                    bhs       nf@
                    leay      df_cur,u
                    lda       b,y
                    ldy       df_r,u
                    cmpa      b,y
                    blo       lm@
                    bhi       ns@
                    incb
                    bra       c1@
ns@                 inc       df_stop,u
                    lbra      nf@
ce@                 cmpb      df_n,u
                    blo       lm@
                    ldx       df_p,u
                    ldb       ,x+
                    andcc     #$FE
                    rts
lm@                 stb       df_mm,u
lt@                 ldx       df_p,u
                    ldb       ,x+
                    lbeq      rec@
sk@                 lda       ,x+
                    pshs      a
                    anda      #15
                    bne       s1@
                    lda       ,x+
s1@                 tst       ,s+
                    bpl       s2@
                    leax      1,x
s2@                 pshs      b
                    tfr       a,b
                    abx
                    puls      b
                    decb
                    bne       sk@
                    lbra      rec@
nb@                 ldd       df_k,u
                    addd      #1
                    std       df_k,u
                    lbra      kl@

y_put               pshs      b
                    lda       KV_ny,u
                    adda      ,s
                    cmpa      #MAXY
                    bhi       x@
                    ldb       KV_ny,u
                    sta       KV_ny,u
                    leay      KV_ybuf,u
                    leay      b,y
                    puls      b
                    lbra      cpyb
x@                  puls      b,pc

y_putk              sta       KV_tmp,u
                    leax      KV_tmp,u
                    ldb       #1
                    lbra      y_put

y_putfw             suba      #$20
                    ldb       #2
                    mul
                    leax      KT_fw,pcr
                    leax      d,x
                    ldb       #2
                    lbra      y_put

roma_shift          dec       KV_nroma,u
                    leax      KV_roma+1,u
                    leay      KV_roma,u
                    ldb       #5
                    lbra      cpyb

roma_look           clr       rl_pfx,u
                    clr       rl_ex,u
                    clr       rl_ex+1,u
                    leay      KT_roma,pcr
e@                  tst       ,y
                    beq       d@
                    leax      KV_roma,u
                    ldb       KV_nroma,u
                    pshs      y
c@                  lda       ,y+
                    cmpa      ,x+
                    bne       n@
                    decb
                    bne       c@
                    puls      y
                    ldb       KV_nroma,u
                    cmpb      #5
                    bhs       ex@
                    lda       b,y
                    bne       pf@
ex@                 sty       rl_ex,u
                    bra       nx@
pf@                 lda       #1
                    sta       rl_pfx,u
                    bra       nx@
n@                  puls      y
nx@                 leay      12,y
                    bra       e@
d@                  rts

roma_feed           ldb       KV_nroma,u
                    cmpb      #5
                    blo       a@
                    pshs      a
                    lda       KV_roma,u
                    lbsr      y_putfw
                    lbsr      roma_shift
                    puls      a
a@                  leax      KV_roma,u
                    ldb       KV_nroma,u
                    sta       b,x
                    inc       KV_nroma,u
lp@                 tst       KV_nroma,u
                    beq       r@
                    lbsr      roma_look
                    ldx       rl_ex,u
                    beq       nex@
                    ldb       5,x
                    leax      6,x
                    lbsr      y_put
                    clr       KV_nroma,u
r@                  rts
nex@                tst       rl_pfx,u
                    bne       r@
                    lda       KV_roma,u
                    ldb       KV_nroma,u
                    cmpb      #2
                    blo       fw@
                    cmpa      KV_roma+1,u
                    bne       nn@
                    cmpa      #'b
                    blo       nn@
                    cmpa      #'z
                    bhi       nn@
                    cmpa      #'e
                    beq       nn@
                    cmpa      #'i
                    beq       nn@
                    cmpa      #'o
                    beq       nn@
                    cmpa      #'u
                    beq       nn@
                    cmpa      #'n
                    beq       nn@
                    lda       #K_XTU
                    lbsr      y_putk
                    bra       sh@
nn@                 cmpa      #'n
                    bne       fw@
                    lda       #K_N
                    lbsr      y_putk
                    bra       sh@
fw@                 lbsr      y_putfw
sh@                 lbsr      roma_shift
                    bra       lp@

roma_flush          tst       KV_nroma,u
                    beq       r@
                    lda       KV_roma,u
                    cmpa      #'n
                    bne       f@
                    lda       #K_N
                    lbsr      y_putk
                    bra       s@
f@                  lbsr      y_putfw
s@                  lbsr      roma_shift
                    bra       roma_flush
r@                  rts

ch_feed             tst       KV_alpha,u
                    bne       fw@
                    cmpa      #'A
                    blo       rf@
                    cmpa      #'Z
                    bhi       rf@
                    pshs      a
                    lbsr      roma_flush
                    puls      a
                    ldb       #1
                    stb       KV_alpha,u
fw@                 lbra      y_putfw
rf@                 lbra      roma_feed

kk_voice            cmpb      #1
                    bne       h@
                    cmpa      #K_U
                    bne       k@
                    lda       #K_VU
                    rts
k@                  cmpa      #$0B
                    blo       h@
                    cmpa      #$1D
                    bhi       t@
                    bita      #1
                    beq       h@
                    inca
                    rts
t@                  cmpa      #$1F
                    beq       i@
                    cmpa      #$21
                    beq       i@
                    cmpa      #$24
                    beq       i@
                    cmpa      #$26
                    beq       i@
                    cmpa      #$28
                    bne       h@
i@                  inca
                    rts
h@                  cmpa      #$2F
                    beq       p@
                    cmpa      #$32
                    beq       p@
                    cmpa      #$35
                    beq       p@
                    cmpa      #$38
                    beq       p@
                    cmpa      #$3B
                    beq       p@
                    clra
                    rts
p@                  pshs      b
                    adda      ,s+
                    rts

hk_feed             ldb       #1
                    cmpa      #$DE
                    blo       n@
                    beq       v@
                    ldb       #2
v@                  stb       KV_tmp+1,u
                    lda       KV_ny,u
                    beq       sym@
                    leax      KV_ybuf-1,u
                    lda       a,x
                    lbsr      is_kana
                    bcs       sym@
                    ldb       KV_tmp+1,u
                    lbsr      kk_voice
                    tsta
                    beq       sym@
                    ldb       KV_ny,u
                    leax      KV_ybuf-1,u
                    sta       b,x
                    rts
sym@                lda       #$81
                    sta       KV_tmp,u
                    lda       #$4A
                    ldb       KV_tmp+1,u
                    cmpb      #1
                    beq       s1@
                    inca
s1@                 sta       KV_tmp+1,u
                    leax      KV_tmp,u
                    ldb       #2
                    lbra      y_put
n@                  suba      #$A1
                    ldb       #3
                    mul
                    leax      KT_hk,pcr
                    leax      d,x
                    ldb       ,x+
                    lbra      y_put

kana_lim            leax      KV_ybuf,u
l@                  cmpb      KV_ny,u
                    bhs       x@
                    lda       b,x
                    lbsr      is_kana
                    bcs       x@
                    incb
                    bra       l@
x@                  rts

reach               sty       rc_r,u
                    ldb       #(MAXY+2)/2
                    lbsr      zfill
                    leay      rvbuf,u
                    ldb       #(MAXY+2)/2
                    lbsr      zfill
                    ldx       rc_r,u
                    ldb       rc_from,u
                    lda       #1
                    sta       b,x
                    tst       rc_mode,u
                    beq       z@
                    leax      rvbuf,u
                    sta       b,x
z@                  stb       rc_pos,u
pl@                 ldb       rc_pos,u
                    cmpb      rc_lim,u
                    lbhs      d@
                    ldx       rc_r,u
                    tst       b,x
                    lbeq      pn@
                    leax      KV_ybuf,u
                    lda       b,x
                    sta       KV_tmp+1,u
                    leax      KT_fuz,pcr
                    lda       ,x+
                    sta       rc_cnt,u
fl@                 stx       rc_f,u
                    lda       2,x
                    cmpa      KV_tmp+1,u
                    bne       fn@
                    ldb       rc_pos,u
                    lda       ,x
                    bita      #KS_VERB
                    beq       f1@
                    leay      rvbuf,u
                    tst       b,y
                    beq       fn@
f1@                 cmpb      rc_from,u
                    bne       f2@
                    tst       rc_mode,u
                    beq       f2@
                    bita      #KS_NOUN
                    bne       fn@
                    lda       rc_mode,u
                    cmpa      #RM_ONBIN
                    bne       f2@
                    lda       2,x
                    cmpa      #$1F
                    beq       f2@
                    cmpa      #$20
                    beq       f2@
                    cmpa      #$26
                    beq       f2@
                    cmpa      #$27
                    bne       fn@
f2@                 ldb       rc_pos,u
                    addb      1,x
                    cmpb      rc_lim,u
                    bhi       fn@
                    stb       KV_tmp,u
                    ldb       rc_pos,u
                    leay      KV_ybuf,u
                    leay      b,y
                    ldb       1,x
                    leax      2,x
                    lbsr      cmpn
                    bne       fn@
                    ldx       rc_r,u
                    ldb       rc_pos,u
                    lda       b,x
                    inca
                    ldb       KV_tmp,u
                    tst       b,x
                    beq       st@
                    cmpa      b,x
                    bhs       ns@
st@                 sta       b,x
ns@                 ldx       rc_f,u
                    lda       ,x
                    bita      #KS_VERB|KS_VERBAL
                    beq       fn@
                    leay      rvbuf,u
                    lda       #1
                    sta       b,y
fn@                 ldx       rc_f,u
                    ldb       1,x
                    addb      #2
                    abx
                    dec       rc_cnt,u
                    lbne      fl@
pn@                 inc       rc_pos,u
                    lbra      pl@
d@                  rts

cand_add            lda       ca_tl,u
                    adda      ca_nl,u
                    cmpa      #TXT
                    lbhi      r@
                    ldb       KV_ncand,u
                    cmpb      #MAXC
                    lbhs      r@
                    sta       ca_n,u
                    ldx       ca_tx,u
                    leay      cbuf,u
                    ldb       ca_tl,u
                    lbsr      cpyb
                    ldx       ca_tail,u
                    ldb       ca_nl,u
                    lbsr      cpyb
                    clr       KV_tmp,u
dl@                 ldb       KV_tmp,u
                    cmpb      KV_ncand,u
                    bhs       add@
                    leax      KV_cn,u
                    lda       b,x
                    cmpa      ca_n,u
                    bne       dn@
                    lbsr      ct_ptr
                    leay      cbuf,u
                    ldb       ca_n,u
                    lbsr      cmpn
                    beq       r@
dn@                 inc       KV_tmp,u
                    bra       dl@
add@                leax      KV_cn,u
                    lda       ca_n,u
                    sta       b,x
                    leax      KV_ccost,u
                    lslb
                    abx
                    ldd       ca_cost,u
                    std       ,x
                    ldb       KV_ncand,u
                    lbsr      ct_ptr
                    tfr       x,y
                    leax      cbuf,u
                    ldb       ca_n,u
                    lbsr      cpyb
                    inc       KV_ncand,u
r@                  rts

seg_cost            ldx       #C_SEG+7
                    cmpb      #1
                    bls       a@
                    decb
                    lda       #C_FUZ
                    mul
                    leax      d,x
a@                  ldb       sc_fq,u
                    negb
                    sex
                    leax      d,x
                    lda       sc_wc,u
                    bne       c@
                    ldb       sc_p,u
                    cmpb      #1
                    bne       o@
                    leax      C_ONE,x
                    bra       o@
c@                  leax      C_CONJ,x
o@                  tst       sc_p,u
                    bne       h@
                    leax      C_BUILTIN,x
h@                  ldb       sc_hira,u
                    abx
                    tfr       x,d
                    rts

scan_ent            lda       sc_cb,u
                    anda      #$1F
                    sta       sc_wc,u
                    lda       sc_cb,u
                    lsra
                    lsra
                    lsra
                    lsra
                    lsra
                    sta       sc_fq,u
                    lda       #C_HIRA
                    sta       sc_hira,u
                    ldb       sc_tl,u
                    beq       h@
                    ldx       sc_tx,u
hl@                 lda       ,x+
                    lbsr      is_kana
                    bcc       hn@
                    clr       sc_hira,u
                    bra       h@
hn@                 decb
                    bne       hl@
h@                  lda       #1
                    sta       se_ne,u
                    clr       se_list,u
                    clr       se_list+1,u
                    ldb       sc_wc,u
                    beq       je@
                    leax      KT_endp,pcr
                    lslb
                    ldd       b,x
                    leax      d,x
                    lda       ,x+
                    sta       se_ne,u
                    stx       se_list,u
je@                 clr       se_j,u
jl@                 lda       se_j,u
                    cmpa      se_ne,u
                    lbhs      r@
                    lda       sc_st,u
                    adda      sc_p,u
                    sta       se_ie,u
                    clr       rc_mode,u
                    tst       sc_wc,u
                    beq       noe@
                    ldx       se_list,u
                    adda      1,x
                    cmpa      sc_lim,u
                    lbhi      nx@
                    sta       KV_tmp,u
                    ldb       se_ie,u
                    leay      KV_ybuf,u
                    leay      b,y
                    ldb       1,x
                    leax      2,x
                    lbsr      cmpn
                    lbne      nx@
                    lda       KV_tmp,u
                    sta       se_ie,u
                    lda       #RM_CONJ
                    ldx       se_list,u
                    ldb       ,x
                    bitb      #KS_ONBIN
                    beq       m@
                    lda       #RM_ONBIN
m@                  sta       rc_mode,u
noe@                lda       se_ie,u
                    cmpa      sc_st,u
                    lbeq      nx@
                    sta       rc_from,u
                    lda       sc_lim,u
                    sta       rc_lim,u
                    leay      rbuf,u
                    lbsr      reach
                    lda       rc_mode,u
                    cmpa      #RM_ONBIN
                    bne       nob@
                    leax      rbuf,u
                    ldb       se_ie,u
                    clr       b,x
nob@                tst       sc_L,u
                    bne       lst@
                    ldb       se_ie,u
                    stb       se_end,u
el@                 ldb       se_end,u
                    cmpb      sc_lim,u
                    bhi       nx@
                    leax      rbuf,u
                    lda       b,x
                    beq       en@
                    deca
                    tfr       a,b
                    lbsr      seg_cost
                    pshs      d
                    leax      dr_ec,u
                    ldb       se_end,u
                    lslb
                    abx
                    puls      d
                    cmpd      ,x
                    bhs       en@
                    std       ,x
en@                 inc       se_end,u
                    bra       el@
lst@                lda       sc_st,u
                    adda      sc_L,u
                    cmpa      sc_lim,u
                    bhi       nx@
                    cmpa      se_ie,u
                    blo       nx@
                    leax      rbuf,u
                    ldb       a,x
                    beq       nx@
                    decb
                    lbsr      seg_cost
                    std       ca_cost,u
                    ldd       sc_tx,u
                    std       ca_tx,u
                    lda       sc_tl,u
                    sta       ca_tl,u
                    ldb       sc_st,u
                    addb      sc_p,u
                    leax      KV_ybuf,u
                    abx
                    stx       ca_tail,u
                    lda       sc_L,u
                    suba      sc_p,u
                    sta       ca_nl,u
                    lbsr      cand_add
nx@                 ldx       se_list,u
                    beq       nj@
                    ldb       1,x
                    addb      #2
                    abx
                    stx       se_list,u
nj@                 inc       se_j,u
                    lbra      jl@
r@                  rts

scan                clr       sc_p,u
                    lda       #WC_SX|(3<<5)
                    sta       sc_cb,u
                    clr       sc_tl,u
                    clr       sc_tx,u
                    clr       sc_tx+1,u
                    lbsr      scan_ent
                    lda       #1
                    sta       sc_p,u
pl@                 lda       sc_p,u
                    cmpa      #15
                    lbhi      r@
                    adda      sc_st,u
                    cmpa      sc_lim,u
                    lbhi      r@
                    ldb       sc_st,u
                    leax      KV_ybuf,u
                    abx
                    lda       sc_p,u
                    lbsr      dic_find
                    bcs       np@
                    stx       sc_q,u
                    stb       sc_nc,u
                    clr       sc_i,u
cl@                 lda       sc_i,u
                    cmpa      sc_nc,u
                    bhs       np@
                    ldx       sc_q,u
                    lda       ,x+
                    pshs      a
                    anda      #15
                    sta       sc_tl,u
                    clrb
                    tsta
                    bne       t1@
                    lda       ,x+
                    sta       sc_tl,u
t1@                 tst       ,s
                    bpl       t2@
                    ldb       ,x+
t2@                 tst       sc_tl,u
                    bne       t3@
                    pshs      b
                    ldb       sc_st,u
                    leay      KV_ybuf,u
                    leay      b,y
                    sty       sc_tx,u
                    lda       sc_p,u
                    sta       sc_tl,u
                    puls      b
                    bra       t4@
t3@                 stx       sc_tx,u
                    pshs      b
                    ldb       sc_tl,u
                    abx
                    puls      b
t4@                 stx       sc_q,u
                    puls      a
                    anda      #$70
                    lsla
                    pshs      b
                    ora       ,s+
                    sta       sc_cb,u
                    lbsr      scan_ent
                    inc       sc_i,u
                    bra       cl@
np@                 tst       df_stop,u
                    bne       r@
                    inc       sc_p,u
                    lbra      pl@
r@                  rts

dp_run              leax      dr_cost,u
                    ldb       dr_st,u
                    lslb
                    abx
                    lda       dr_lim,u
                    suba      dr_st,u
                    inca
                    sta       KV_tmp,u
                    ldd       #C_INF
c0@                 std       ,x++
                    dec       KV_tmp,u
                    bne       c0@
                    leax      dr_cost,u
                    ldb       dr_st,u
                    lslb
                    abx
                    ldd       #0
                    std       ,x
                    lda       dr_st,u
                    sta       dr_i,u
il@                 lda       dr_i,u
                    cmpa      dr_lim,u
                    lbhs      bt@
                    leax      dr_cost,u
                    ldb       dr_i,u
                    lslb
                    abx
                    ldd       ,x
                    cmpd      #C_INF
                    lbeq      in@
                    leax      dr_ec,u
                    ldb       dr_i,u
                    lslb
                    abx
                    lda       dr_lim,u
                    suba      dr_i,u
                    inca
                    sta       KV_tmp,u
                    ldd       #C_INF
e0@                 std       ,x++
                    dec       KV_tmp,u
                    bne       e0@
                    lda       dr_i,u
                    sta       sc_st,u
                    lda       dr_lim,u
                    sta       sc_lim,u
                    clr       sc_L,u
                    lbsr      scan
                    lda       dr_i,u
                    sta       rc_from,u
                    lda       dr_lim,u
                    sta       rc_lim,u
                    clr       rc_mode,u
                    leay      dr_r,u
                    lbsr      reach
                    lda       dr_i,u
                    inca
                    sta       dr_k,u
kl@                 lda       dr_k,u
                    cmpa      dr_lim,u
                    lbhi      in@
                    leax      dr_ec,u
                    ldb       dr_k,u
                    lslb
                    abx
                    ldd       ,x
                    std       KV_tmp,u
                    leax      dr_r,u
                    ldb       dr_k,u
                    lda       b,x
                    beq       u@
                    ldb       #C_FUZ
                    mul
                    cmpd      KV_tmp,u
                    bhs       u@
                    std       KV_tmp,u
u@                  lda       dr_i,u
                    inca
                    cmpa      dr_k,u
                    bne       w@
                    ldd       KV_tmp,u
                    cmpd      #C_UNK
                    bls       w@
                    ldd       #C_UNK
                    std       KV_tmp,u
w@                  ldd       KV_tmp,u
                    cmpd      #C_INF
                    beq       kn@
                    leax      dr_cost,u
                    ldb       dr_i,u
                    lslb
                    abx
                    ldd       ,x
                    addd      KV_tmp,u
                    std       KV_tmp,u
                    leax      dr_cost,u
                    ldb       dr_k,u
                    lslb
                    abx
                    ldd       KV_tmp,u
                    cmpd      ,x
                    bhs       kn@
                    std       ,x
                    leax      dr_prev,u
                    ldb       dr_k,u
                    lda       dr_i,u
                    sta       b,x
kn@                 inc       dr_k,u
                    lbra      kl@
in@                 inc       dr_i,u
                    lbra      il@
bt@                 clr       dr_n,u
                    lda       dr_lim,u
b1@                 cmpa      dr_st,u
                    bls       rv@
                    leax      rs_ends,u
                    ldb       dr_n,u
                    sta       b,x
                    inc       dr_n,u
                    leax      dr_prev,u
                    lda       a,x
                    bra       b1@
rv@                 leax      rs_ends,u
                    ldb       dr_n,u
                    leay      b,x
r1@                 leay      -1,y
                    pshs      y
                    cmpx      ,s++
                    bhs       r2@
                    lda       ,x
                    ldb       ,y
                    stb       ,x+
                    sta       ,y
                    bra       r1@
r2@                 rts

cand_sort           lda       #1
                    sta       cs_i,u
il@                 lda       cs_i,u
                    cmpa      KV_ncand,u
                    lbhs      r@
                    tfr       a,b
                    leax      KV_cn,u
                    lda       b,x
                    sta       cs_n,u
                    leax      KV_ccost,u
                    lslb
                    abx
                    ldd       ,x
                    std       cs_c,u
                    ldb       cs_i,u
                    lbsr      ct_ptr
                    leay      kbuf,u
                    ldb       cs_n,u
                    lbsr      cpyb
                    lda       cs_i,u
                    sta       cs_j,u
jl@                 ldb       cs_j,u
                    beq       jd@
                    decb
                    leax      KV_ccost,u
                    lslb
                    abx
                    ldd       ,x
                    cmpd      cs_c,u
                    bls       jd@
                    std       2,x
                    ldb       cs_j,u
                    decb
                    leax      KV_cn,u
                    abx
                    lda       ,x
                    sta       1,x
                    pshs      a
                    lbsr      ct_ptr
                    leay      64,x
                    puls      b
                    lbsr      cpyb
                    dec       cs_j,u
                    bra       jl@
jd@                 ldb       cs_j,u
                    leax      KV_cn,u
                    lda       cs_n,u
                    sta       b,x
                    leax      KV_ccost,u
                    lslb
                    abx
                    ldd       cs_c,u
                    std       ,x
                    ldb       cs_j,u
                    lbsr      ct_ptr
                    tfr       x,y
                    leax      kbuf,u
                    ldb       cs_n,u
                    lbsr      cpyb
                    inc       cs_i,u
                    lbra      il@
r@                  rts

to_kata             stx       tk_y,u
                    sty       tk_t,u
                    stb       tk_n,u
                    clr       tk_i,u
                    clr       tk_o,u
l@                  lda       tk_i,u
                    cmpa      tk_n,u
                    lbhs      d@
                    ldx       tk_y,u
                    lda       a,x
                    lbsr      is_kana
                    bcs       s@
                    lda       tk_o,u
                    adda      #2
                    cmpa      #TXT
                    lbhi      f@
                    ldy       tk_t,u
                    ldb       tk_o,u
                    lda       #KT_KATA
                    sta       b,y
                    clr       tk_c,u
c@                  lda       tk_i,u
                    adda      tk_c,u
                    cmpa      tk_n,u
                    bhs       ce@
                    ldx       tk_y,u
                    lda       a,x
                    lbsr      is_kana
                    bcs       ce@
                    ldb       tk_c,u
                    cmpb      #255
                    bhs       ce@
                    addb      tk_o,u
                    addb      #2
                    cmpb      #TXT
                    bhs       ce@
                    ldy       tk_t,u
                    sta       b,y
                    inc       tk_c,u
                    bra       c@
ce@                 ldy       tk_t,u
                    ldb       tk_o,u
                    incb
                    lda       tk_c,u
                    sta       b,y
                    adda      tk_i,u
                    sta       tk_i,u
                    lda       tk_o,u
                    adda      #2
                    adda      tk_c,u
                    sta       tk_o,u
                    bra       l@
s@                  lda       tk_o,u
                    adda      #2
                    cmpa      #TXT
                    bhi       f@
                    ldx       tk_y,u
                    ldb       tk_i,u
                    abx
                    ldy       tk_t,u
                    ldb       tk_o,u
                    leay      b,y
                    ldd       ,x
                    std       ,y
                    lda       tk_i,u
                    adda      #2
                    sta       tk_i,u
                    lda       tk_o,u
                    adda      #2
                    sta       tk_o,u
                    lbra      l@
d@                  clra
                    ldb       tk_o,u
                    rts
f@                  ldd       #-1
                    rts

cand_front          stb       cs_j,u
                    leax      KV_cn,u
                    lda       b,x
                    sta       cs_n,u
                    lbsr      ct_ptr
                    leay      kbuf,u
                    ldb       cs_n,u
                    lbsr      cpyb
l@                  ldb       cs_j,u
                    beq       e@
                    decb
                    leax      KV_cn,u
                    abx
                    lda       ,x
                    sta       1,x
                    pshs      a
                    lbsr      ct_ptr
                    leay      64,x
                    puls      b
                    lbsr      cpyb
                    dec       cs_j,u
                    bra       l@
e@                  lda       cs_n,u
                    sta       KV_cn,u
                    leay      KV_ct,u
                    leax      kbuf,u
                    ldb       cs_n,u
                    lbra      cpyb

lrn_size            leax      KV_lrn,u
                    leax      d,x
                    ldb       ,x
                    abx
                    lda       1,x
                    pshs      a
                    addb      ,s+
                    clra
                    addd      #2
                    rts

lrn_next            ldd       la_p,u
                    lbsr      lrn_size
                    addd      la_p,u
                    std       la_p,u
                    rts

learn_apply         ldd       #0
                    std       la_p,u
                    std       la_no,u
a@                  ldd       la_p,u
                    cmpd      KV_nlrn,u
                    bhs       b@
                    ldd       la_no,u
                    cmpd      #LRNSZ/4
                    bhs       b@
                    leax      KV_dtxt,u
                    lslb
                    rola
                    leax      d,x
                    ldd       la_p,u
                    std       ,x
                    ldd       la_no,u
                    addd      #1
                    std       la_no,u
                    lbsr      lrn_next
                    bra       a@
b@                  ldd       la_no,u
                    lbeq      r@
                    subd      #1
                    std       la_no,u
                    leax      KV_dtxt,u
                    lslb
                    rola
                    leax      d,x
                    ldd       ,x
                    leax      KV_lrn,u
                    leax      d,x
                    lda       ,x+
                    cmpa      la_ny,u
                    bne       b@
                    ldy       la_y,u
                    ldb       la_ny,u
                    lbsr      cmpn
                    bne       b@
                    stx       la_p,u
                    clr       cs_i,u
c@                  ldb       cs_i,u
                    cmpb      KV_ncand,u
                    bhs       b@
                    leax      KV_cn,u
                    lda       b,x
                    ldx       la_p,u
                    cmpa      ,x
                    bne       cn@
                    lbsr      ct_ptr
                    ldy       la_p,u
                    ldb       ,y+
                    lbsr      cmpn
                    bne       cn@
                    ldb       cs_i,u
                    lbsr      cand_front
                    bra       b@
cn@                 inc       cs_i,u
                    bra       c@
r@                  rts

learn_add           lda       la_ny,u
                    adda      la_nt,u
                    tfr       a,b
                    clra
                    addd      #2
                    std       la_sz,u
                    ldd       #0
                    std       la_p,u
a@                  ldd       la_p,u
                    cmpd      KV_nlrn,u
                    lbhs      c@
                    lbsr      lrn_size
                    std       la_no,u
                    cmpd      la_sz,u
                    bne       nx@
                    leax      KV_lrn,u
                    ldd       la_p,u
                    leax      d,x
                    lda       ,x+
                    cmpa      la_ny,u
                    bne       nx@
                    ldy       la_y,u
                    ldb       la_ny,u
                    lbsr      cmpn
                    bne       nx@
                    leax      1,x
                    ldy       la_t,u
                    ldb       la_nt,u
                    lbsr      cmpn
                    bne       nx@
                    leay      KV_lrn,u
                    ldd       la_p,u
                    leay      d,y
                    tfr       y,x
                    ldd       la_no,u
                    leax      d,x
                    ldd       KV_nlrn,u
                    subd      la_p,u
                    subd      la_no,u
                    lbsr      movf
                    ldd       KV_nlrn,u
                    subd      la_no,u
                    std       KV_nlrn,u
                    bra       c@
nx@                 ldd       la_p,u
                    addd      la_no,u
                    std       la_p,u
                    bra       a@
c@                  ldd       la_sz,u
                    cmpd      #LRNSZ
                    lbhi      r@
t@                  ldd       KV_nlrn,u
                    addd      la_sz,u
                    cmpd      #LRNSZ
                    bls       ins@
                    ldd       #0
                    std       la_p,u
                    std       la_no,u
l@                  ldd       la_p,u
                    cmpd      KV_nlrn,u
                    bhs       le@
                    std       la_no,u
                    lbsr      lrn_next
                    bra       l@
le@                 ldd       la_no,u
                    std       KV_nlrn,u
                    bra       t@
ins@                leax      KV_lrn,u
                    ldd       KV_nlrn,u
                    leax      d,x
                    tfr       x,y
                    ldd       la_sz,u
                    leay      d,y
                    ldd       KV_nlrn,u
                    lbsr      movb
                    leay      KV_lrn,u
                    lda       la_ny,u
                    sta       ,y+
                    ldx       la_y,u
                    ldb       la_ny,u
                    lbsr      cpyb
                    lda       la_nt,u
                    sta       ,y+
                    ldx       la_t,u
                    ldb       la_nt,u
                    lbsr      cpyb
                    ldd       KV_nlrn,u
                    addd      la_sz,u
                    std       KV_nlrn,u
r@                  rts

seg_text            ldb       SG_SEL,x
                    cmpb      KV_ncand,u
                    bhs       r@
                    pshs      x
                    leay      KV_cn,u
                    lda       b,y
                    sta       SG_NT,x
                    lbsr      ct_ptr
                    puls      y
                    ldb       SG_NT,y
                    leay      SG_T,y
                    lbra      cpyb
r@                  rts

build_list          lbsr      seg_ptr
                    stx       bl_s,u
                    clr       KV_ncand,u
                    ldb       SG_ST,x
                    leay      KV_ybuf,u
                    lda       b,y
                    lbsr      is_kana
                    bcs       nk@
                    lbsr      kana_lim
                    stb       sc_lim,u
                    ldx       bl_s,u
                    lda       SG_ST,x
                    sta       sc_st,u
                    lda       SG_LEN,x
                    sta       sc_L,u
                    lbsr      scan
                    lbsr      cand_sort
nk@                 ldx       bl_s,u
                    lda       SG_LEN,x
                    cmpa      #TXT
                    bhi       k@
                    sta       ca_tl,u
                    clr       ca_nl,u
                    ldb       SG_ST,x
                    leay      KV_ybuf,u
                    leay      b,y
                    sty       ca_tx,u
                    ldd       #C_INF
                    std       ca_cost,u
                    lbsr      cand_add
k@                  ldx       bl_s,u
                    lda       SG_LEN,x
                    ldb       SG_ST,x
                    pshs      a
                    leax      KV_ybuf,u
                    abx
                    puls      b
                    leay      kbuf,u
                    lbsr      to_kata
                    cmpd      #0
                    ble       la@
                    stb       ca_tl,u
                    clr       ca_nl,u
                    leax      kbuf,u
                    stx       ca_tx,u
                    ldd       #C_INF
                    std       ca_cost,u
                    lbsr      cand_add
la@                 ldx       bl_s,u
                    ldb       SG_ST,x
                    lda       SG_LEN,x
                    sta       la_ny,u
                    leay      KV_ybuf,u
                    leay      b,y
                    sty       la_y,u
                    lbsr      learn_apply
                    ldx       bl_s,u
                    lda       SG_SEL,x
                    cmpa      KV_ncand,u
                    blo       r@
                    clr       SG_SEL,x
r@                  rts

resegment           sta       KV_nseg,u
                    stb       rs_pos,u
                    clr       rs_ne,u
                    clr       rs_k,u
l@                  lda       rs_pos,u
                    cmpa      KV_ny,u
                    lbhs      e@
                    lda       KV_nseg,u
                    cmpa      #MAXSEG
                    lbhs      e@
                    ldb       KV_nseg,u
                    lbsr      seg_ptr
                    stx       rs_s,u
                    clr       rs_len,u
                    lda       rs_k,u
                    cmpa      rs_ne,u
                    bhs       nk@
                    leax      rs_ends,u
                    lda       a,x
                    suba      rs_pos,u
                    sta       rs_len,u
                    inc       rs_k,u
                    bra       ln@
nk@                 leax      KV_ybuf,u
                    ldb       rs_pos,u
                    lda       b,x
                    lbsr      is_kana
                    bcc       dp@
ns@                 lda       rs_pos,u
                    adda      rs_len,u
                    cmpa      KV_ny,u
                    bhs       ln@
                    leax      KV_ybuf,u
                    lda       a,x
                    lbsr      is_kana
                    bcc       ln@
                    lda       rs_len,u
                    adda      #2
                    sta       rs_len,u
                    bra       ns@
dp@                 ldb       rs_pos,u
                    stb       dr_st,u
                    lbsr      kana_lim
                    stb       dr_lim,u
                    lbsr      dp_run
                    lda       dr_n,u
                    sta       rs_ne,u
                    lda       #1
                    sta       rs_k,u
                    lda       rs_ends,u
                    suba      rs_pos,u
                    sta       rs_len,u
ln@                 lda       KV_nseg,u
                    cmpa      #MAXSEG-1
                    bne       st@
                    lda       KV_ny,u
                    suba      rs_pos,u
                    sta       rs_len,u
st@                 ldx       rs_s,u
                    lda       rs_pos,u
                    sta       SG_ST,x
                    lda       rs_len,u
                    sta       SG_LEN,x
                    clr       SG_SEL,x
                    ldb       KV_nseg,u
                    lbsr      build_list
                    ldx       rs_s,u
                    lbsr      seg_text
                    inc       KV_nseg,u
                    lda       rs_pos,u
                    adda      rs_len,u
                    sta       rs_pos,u
                    lbra      l@
e@                  lda       KV_focus,u
                    cmpa      KV_nseg,u
                    blo       f@
                    lda       KV_nseg,u
                    deca
                    sta       KV_focus,u
f@                  ldb       KV_focus,u
                    lbra      build_list

clear               clr       KV_nroma,u
                    clr       KV_ny,u
                    clr       KV_nraw,u
                    clr       KV_conv,u
                    clr       KV_nseg,u
                    clr       KV_focus,u
                    clr       KV_ncand,u
                    rts

kana_sjis           cmpa      #K_CHO
                    bne       v@
                    ldd       #$815B
                    rts
v@                  cmpa      #K_VU
                    bne       k@
                    ldd       #$8394
                    rts
k@                  tstb
                    beq       h@
                    adda      #$3F
                    cmpa      #$7F
                    blo       k1@
                    inca
k1@                 tfr       a,b
                    lda       #$83
                    rts
h@                  adda      #$9E
                    tfr       a,b
                    lda       #$82
                    rts

put2                pshs      d
                    ldd       tc_o,u
                    addd      #2
                    cmpd      tc_max,u
                    bgt       f@
                    ldx       tc_out,u
                    ldd       tc_o,u
                    leax      d,x
                    puls      d
                    std       ,x
                    ldd       tc_o,u
                    addd      #2
                    std       tc_o,u
                    andcc     #$FE
                    rts
f@                  puls      d
                    orcc      #1
                    rts

text_conv           clr       tc_i,u
                    ldd       #0
                    std       tc_o,u
l@                  lda       tc_i,u
                    cmpa      tc_n,u
                    lbhs      d@
                    ldx       tc_t,u
                    ldb       tc_i,u
                    abx
                    lda       ,x
                    lbsr      is_kana
                    bcs       nk@
                    inc       tc_i,u
                    ldb       tc_mode,u
                    cmpb      #2
                    beq       hk@
                    lbsr      kana_sjis
                    lbsr      put2
                    lbcs      f@
                    bra       l@
hk@                 tfr       a,b
                    clra
                    lslb
                    rola
                    leax      KT_hkrev,pcr
                    leax      d,x
                    ldd       tc_o,u
                    addd      #2
                    cmpd      tc_max,u
                    lbgt      f@
                    ldy       tc_out,u
                    ldd       tc_o,u
                    leay      d,y
                    lda       ,x
                    sta       ,y+
                    ldb       1,x
                    beq       h1@
                    stb       ,y+
h1@                 tfr       y,d
                    subd      tc_out,u
                    std       tc_o,u
                    bra       l@
nk@                 cmpa      #KT_KATA
                    bne       sj@
                    ldb       tc_i,u
                    incb
                    cmpb      tc_n,u
                    bhs       sj@
                    ldb       1,x
                    stb       tc_c,u
                    lda       tc_i,u
                    adda      #2
                    sta       tc_i,u
ka@                 tst       tc_c,u
                    lbeq      l@
                    lda       tc_i,u
                    cmpa      tc_n,u
                    lbhs      l@
                    ldx       tc_t,u
                    ldb       tc_i,u
                    abx
                    lda       ,x
                    ldb       #1
                    lbsr      kana_sjis
                    lbsr      put2
                    lbcs      f@
                    inc       tc_i,u
                    dec       tc_c,u
                    bra       ka@
sj@                 cmpa      #$81
                    lblo      sk@
                    ldb       tc_i,u
                    incb
                    cmpb      tc_n,u
                    lbhs      sk@
                    ldb       1,x
                    std       KV_tmp,u
                    lda       tc_mode,u
                    cmpa      #2
                    bne       p2@
                    leay      KT_hk+1,pcr
                    lda       #$A1
h5@                 ldx       ,y
                    cmpx      KV_tmp,u
                    beq       hf@
                    leay      3,y
                    inca
                    cmpa      #$A6
                    blo       h5@
                    bra       p2@
hf@                 sta       KV_tmp,u
                    ldd       tc_o,u
                    addd      #1
                    cmpd      tc_max,u
                    bgt       f@
                    ldx       tc_out,u
                    ldd       tc_o,u
                    leax      d,x
                    lda       KV_tmp,u
                    sta       ,x
                    ldd       tc_o,u
                    addd      #1
                    std       tc_o,u
                    bra       i2@
p2@                 ldd       KV_tmp,u
                    lbsr      put2
                    bcs       f@
i2@                 lda       tc_i,u
                    adda      #2
                    sta       tc_i,u
                    lbra      l@
sk@                 inc       tc_i,u
                    lbra      l@
d@                  ldd       tc_o,u
                    rts
f@                  ldd       #-1
                    rts

to_conv             ldy       to_out,u
                    ldd       to_o,u
                    leay      d,y
                    sty       tc_out,u
                    ldd       to_max,u
                    subd      to_o,u
                    std       tc_max,u
                    lbsr      text_conv
                    cmpd      #0
                    blt       f@
                    addd      to_o,u
                    std       to_o,u
                    andcc     #$FE
                    rts
f@                  orcc      #1
                    rts

text_out            stx       to_t,u
                    stb       to_n,u
                    sty       to_out,u
                    clr       to_i,u
                    ldd       #0
                    std       to_o,u
l@                  lda       to_i,u
                    cmpa      to_n,u
                    lbhs      d@
                    ldx       to_t,u
                    ldb       to_i,u
                    abx
                    lda       ,x
                    ldb       to_i,u
                    incb
                    cmpb      to_n,u
                    bhs       nr@
                    cmpa      #KT_RAW
                    bne       nk@
                    ldb       1,x
                    stb       to_c,u
                    clra
                    addd      to_o,u
                    cmpd      to_max,u
                    lbgt      f@
                    leax      2,x
                    ldy       to_out,u
                    ldd       to_o,u
                    leay      d,y
                    ldb       to_c,u
                    lbsr      cpyb
                    ldb       to_c,u
                    clra
                    addd      to_o,u
                    std       to_o,u
                    lda       to_i,u
                    adda      #2
                    adda      to_c,u
                    sta       to_i,u
                    bra       l@
nk@                 cmpa      #KT_KATA
                    bne       nr@
                    ldb       1,x
                    stb       tc_n,u
                    stb       to_c,u
                    leax      2,x
                    stx       tc_t,u
                    lda       #1
                    sta       tc_mode,u
                    lbsr      to_conv
                    bcs       f@
                    lda       to_i,u
                    adda      #2
                    adda      to_c,u
                    sta       to_i,u
                    bra       l@
nr@                 lbsr      is_kana
                    bcs       sj@
                    stx       tc_t,u
                    lda       #1
                    sta       tc_n,u
                    clr       tc_mode,u
                    lbsr      to_conv
                    bcs       f@
                    inc       to_i,u
                    lbra      l@
sj@                 ldb       to_i,u
                    incb
                    cmpb      to_n,u
                    bhs       f@
                    ldd       to_o,u
                    addd      #2
                    cmpd      to_max,u
                    bgt       f@
                    ldy       to_out,u
                    ldd       to_o,u
                    leay      d,y
                    ldd       ,x
                    std       ,y
                    ldd       to_o,u
                    addd      #2
                    std       to_o,u
                    lda       to_i,u
                    adda      #2
                    sta       to_i,u
                    lbra      l@
d@                  ldd       to_o,u
                    rts
f@                  ldd       #-1
                    rts

out_put             pshs      b
                    ldd       #OUTSZ
                    subd      KV_nout,u
                    std       to_max,u
                    leay      KV_out,u
                    ldd       KV_nout,u
                    leay      d,y
                    puls      b
                    lbsr      text_out
                    cmpd      #0
                    ble       r@
                    addd      KV_nout,u
                    std       KV_nout,u
r@                  rts

commit              tst       KV_conv,u
                    bne       cv@
                    lbsr      roma_flush
                    leax      KV_ybuf,u
                    ldb       KV_ny,u
                    lbsr      out_put
                    lbra      clear
cv@                 clr       cs_i,u
c@                  ldb       cs_i,u
                    cmpb      KV_nseg,u
                    lbhs      clear
                    lbsr      seg_ptr
                    stx       bl_s,u
                    ldb       SG_NT,x
                    leax      SG_T,x
                    lbsr      out_put
                    ldx       bl_s,u
                    tst       SG_SEL,x
                    beq       n@
                    ldb       SG_ST,x
                    leay      KV_ybuf,u
                    lda       b,y
                    lbsr      is_kana
                    bcs       n@
                    leay      b,y
                    sty       la_y,u
                    lda       SG_LEN,x
                    sta       la_ny,u
                    lda       SG_NT,x
                    sta       la_nt,u
                    leax      SG_T,x
                    stx       la_t,u
                    lbsr      learn_add
n@                  inc       cs_i,u
                    bra       c@

transform           stx       bl_s,u
                    ldb       SG_ST,x
                    leay      KV_ybuf,u
                    leay      b,y
                    sty       la_y,u
                    ldd       KV_key,u
                    cmpd      #KK_F6
                    bne       f7@
                    ldb       SG_LEN,x
                    cmpb      #TXT
                    lbhi      no@
                    pshs      b
                    leay      SG_T,x
                    ldx       la_y,u
                    lbsr      cpyb
                    puls      b
                    lbra      set@
f7@                 cmpd      #KK_F7
                    bne       f8@
                    ldb       SG_LEN,x
                    leay      SG_T,x
                    ldx       la_y,u
                    lbsr      to_kata
                    lbra      chk@
f8@                 cmpd      #KK_F8
                    bne       f9@
                    ldd       la_y,u
                    std       tc_t,u
                    lda       SG_LEN,x
                    sta       tc_n,u
                    leay      SG_T+2,x
                    sty       tc_out,u
                    ldd       #TXT-2
                    std       tc_max,u
                    lda       #2
                    sta       tc_mode,u
                    lbsr      text_conv
                    cmpd      #0
                    lble      no@
                    ldx       bl_s,u
                    lda       #KT_RAW
                    sta       SG_T,x
                    stb       SG_T+1,x
                    addb      #2
                    bra       set@
f9@                 cmpd      #KK_F9
                    bne       f10@
                    lda       KV_nseg,u
                    cmpa      #1
                    bne       no@
                    lda       KV_nraw,u
                    ble       no@
                    lsla
                    cmpa      #TXT
                    bhi       no@
                    leay      SG_T,x
                    leax      KV_raw,u
                    ldb       KV_nraw,u
fl@                 lda       ,x+
                    pshs      x,b
                    suba      #$20
                    ldb       #2
                    mul
                    leax      KT_fw,pcr
                    leax      d,x
                    ldd       ,x
                    std       ,y++
                    puls      x,b
                    decb
                    bne       fl@
                    ldb       KV_nraw,u
                    lslb
                    bra       set@
f10@                cmpd      #KK_F10
                    bne       no@
                    lda       KV_nseg,u
                    cmpa      #1
                    bne       no@
                    ldb       KV_nraw,u
                    ble       no@
                    addb      #2
                    cmpb      #TXT
                    bhi       no@
                    lda       #KT_RAW
                    sta       SG_T,x
                    ldb       KV_nraw,u
                    stb       SG_T+1,x
                    leay      SG_T+2,x
                    leax      KV_raw,u
                    lbsr      cpyb
                    ldb       KV_nraw,u
                    addb      #2
                    bra       set@
chk@                cmpd      #0
                    ble       no@
set@                ldx       bl_s,u
                    stb       SG_NT,x
                    clr       KV_ncand,u
no@                 rts

y_bs                clrb
                    clr       KV_tmp,u
l@                  cmpb      KV_ny,u
                    bhs       x@
                    stb       KV_tmp,u
                    leax      KV_ybuf,u
                    lda       b,x
                    lbsr      is_kana
                    bcc       k@
                    incb
k@                  incb
                    bra       l@
x@                  lda       KV_tmp,u
                    sta       KV_ny,u
                    rts

key_input           tst       KV_ny,u
                    bne       b@
                    tst       KV_nroma,u
                    bne       b@
                    clr       KV_alpha,u
                    ldd       KV_key,u
                    tsta
                    bne       z@
                    cmpb      #$21
                    blo       z@
                    cmpb      #$7E
                    bhi       k1@
                    lda       #1
                    sta       KV_nraw,u
                    stb       KV_raw,u
                    tfr       b,a
                    lbsr      ch_feed
                    bra       one@
k1@                 cmpb      #$A1
                    blo       z@
                    cmpb      #$DF
                    bhi       z@
                    lda       #-1
                    sta       KV_nraw,u
                    tfr       b,a
                    lbsr      hk_feed
                    bra       one@
z@                  clra
                    clrb
                    rts
one@                ldd       #1
                    rts
b@                  ldd       KV_key,u
                    tsta
                    bne       sw@
                    cmpb      #$21
                    blo       sw@
                    cmpb      #$7E
                    bhi       b1@
                    lda       KV_nraw,u
                    bmi       b0@
                    cmpa      #MAXY
                    bhs       b0@
                    leax      KV_raw,u
                    stb       a,x
                    inc       KV_nraw,u
b0@                 tfr       b,a
                    lbsr      ch_feed
                    bra       one@
b1@                 cmpb      #$A1
                    blo       sw@
                    cmpb      #$DF
                    bhi       sw@
                    pshs      b
                    lbsr      roma_flush
                    lda       #-1
                    sta       KV_nraw,u
                    puls      a
                    lbsr      hk_feed
                    bra       one@
sw@                 cmpd      #$20
                    bne       en@
                    lbsr      roma_flush
                    tst       KV_ny,u
                    beq       one@
                    lda       #1
                    sta       KV_conv,u
                    clr       KV_focus,u
                    clra
                    clrb
                    lbsr      resegment
                    bra       one@
en@                 cmpd      #KK_ENTER
                    bne       bs@
                    lbsr      commit
                    bra       one@
bs@                 cmpd      #KK_BS
                    bne       es@
                    tst       KV_nroma,u
                    beq       by@
                    dec       KV_nroma,u
                    lda       KV_nraw,u
                    ble       one@
                    dec       KV_nraw,u
                    bra       one@
by@                 tst       KV_ny,u
                    beq       one@
                    lbsr      y_bs
                    lda       #-1
                    sta       KV_nraw,u
                    bra       one@
es@                 cmpd      #KK_ESC
                    bne       fk@
                    lbsr      clear
                    bra       one@
fk@                 cmpd      #KK_F6
                    blo       one@
                    cmpd      #KK_F10
                    bhi       one@
                    lbsr      roma_flush
                    tst       KV_ny,u
                    beq       one@
                    lda       #1
                    sta       KV_conv,u
                    sta       KV_nseg,u
                    clr       KV_focus,u
                    leax      KV_seg,u
                    clr       SG_ST,x
                    lda       KV_ny,u
                    sta       SG_LEN,x
                    clr       SG_SEL,x
                    clr       SG_NT,x
                    lbsr      transform
                    leax      KV_seg,u
                    tst       SG_NT,x
                    bne       one@
                    clrb
                    lbsr      build_list
                    leax      KV_seg,u
                    lbsr      seg_text
                    bra       one@

step                leax      KV_ybuf,u
                    lda       b,x
                    lbsr      is_kana
                    ldb       #1
                    bcc       x@
                    incb
x@                  rts

modc                cmpa      KV_ncand,u
                    blo       x@
                    suba      KV_ncand,u
                    bra       modc
x@                  rts

kke_key             std       KV_key,u
                    tst       KV_conv,u
                    lbeq      key_input
                    ldb       KV_focus,u
                    lbsr      seg_ptr
                    stx       kk_f,u
                    ldd       KV_key,u
                    tsta
                    bne       sw@
                    cmpb      #$21
                    blo       sw@
                    cmpb      #$7E
                    bls       cm@
                    cmpb      #$A1
                    blo       sw@
                    cmpb      #$DF
                    bhi       sw@
cm@                 lbsr      commit
                    lbra      key_input
sw@                 cmpd      #$20
                    beq       dn@
                    cmpd      #KK_DOWN
                    bne       up@
dn@                 ldx       kk_f,u
                    tst       KV_ncand,u
                    bne       d1@
bl@                 ldb       KV_focus,u
                    lbsr      build_list
                    ldx       kk_f,u
                    clr       SG_SEL,x
                    bra       st@
d1@                 lda       SG_SEL,x
                    inca
                    lbsr      modc
                    sta       SG_SEL,x
st@                 ldx       kk_f,u
                    lbsr      seg_text
                    lbra      one@
up@                 cmpd      #KK_UP
                    bne       lf@
                    ldx       kk_f,u
                    tst       KV_ncand,u
                    beq       bl@
                    lda       SG_SEL,x
                    adda      KV_ncand,u
                    deca
                    lbsr      modc
                    sta       SG_SEL,x
                    bra       st@
lf@                 cmpd      #KK_LEFT
                    bne       rt@
                    ldx       kk_f,u
                    ldb       SG_ST,x
                    lbsr      step
                    ldx       kk_f,u
                    cmpb      SG_LEN,x
                    lbhs      one@
                    lda       SG_ST,x
                    adda      SG_LEN,x
                    sta       kk_e,u
                    ldb       SG_ST,x
                    stb       kk_l,u
l1@                 cmpb      kk_e,u
                    bhs       l2@
                    stb       kk_l,u
                    pshs      b
                    lbsr      step
                    addb      ,s+
                    bra       l1@
l2@                 ldx       kk_f,u
                    lda       kk_l,u
                    suba      SG_ST,x
                    sta       SG_LEN,x
                    bra       rs@
rt@                 cmpd      #KK_RIGHT
                    bne       tb@
                    ldx       kk_f,u
                    lda       SG_ST,x
                    adda      SG_LEN,x
                    cmpa      KV_ny,u
                    lbhs      one@
                    tfr       a,b
                    lbsr      step
                    ldx       kk_f,u
                    addb      SG_LEN,x
                    stb       SG_LEN,x
rs@                 clr       SG_SEL,x
                    ldb       KV_focus,u
                    lbsr      build_list
                    ldx       kk_f,u
                    lbsr      seg_text
                    ldx       kk_f,u
                    lda       KV_focus,u
                    inca
                    ldb       SG_ST,x
                    addb      SG_LEN,x
                    lbsr      resegment
                    ldx       kk_f,u
                    lbsr      seg_text
                    bra       one@
tb@                 cmpd      #KK_TAB
                    bne       en@
                    lda       KV_focus,u
                    inca
                    cmpa      KV_nseg,u
                    blo       t1@
                    clra
t1@                 sta       KV_focus,u
                    tfr       a,b
                    lbsr      build_list
                    bra       one@
en@                 cmpd      #KK_ENTER
                    bne       bs@
                    lbsr      commit
                    bra       one@
bs@                 cmpd      #KK_BS
                    beq       b1@
                    cmpd      #KK_ESC
                    bne       fk@
b1@                 clr       KV_conv,u
                    clr       KV_nseg,u
                    clr       KV_ncand,u
                    bra       one@
fk@                 cmpd      #KK_F6
                    blo       one@
                    cmpd      #KK_F10
                    bhi       one@
                    ldx       kk_f,u
                    lbsr      transform
one@                ldd       #1
                    rts

kke_disp            ldd       #0
                    std       KV_dcur,u
                    std       KV_dn,u
                    tst       KV_conv,u
                    bne       cv@
                    ldd       #DISP
                    std       to_max,u
                    leax      KV_ybuf,u
                    ldb       KV_ny,u
                    leay      KV_dtxt,u
                    lbsr      text_out
                    cmpd      #0
                    ble       r0@
                    std       KV_dn,u
r0@                 clr       cs_i,u
rl@                 lda       cs_i,u
                    cmpa      KV_nroma,u
                    bhs       ra@
                    ldd       KV_dn,u
                    cmpd      #DISP
                    bhs       ra@
                    leax      KV_dtxt,u
                    leax      d,x
                    leay      KV_roma,u
                    ldb       cs_i,u
                    lda       b,y
                    sta       ,x
                    ldd       KV_dn,u
                    addd      #1
                    std       KV_dn,u
                    inc       cs_i,u
                    bra       rl@
ra@                 ldd       KV_dn,u
                    std       KV_dcur,u
                    tfr       d,y
                    leax      KV_dattr,u
                    clra
                    cmpy      #0
                    beq       r@
z@                  sta       ,x+
                    leay      -1,y
                    bne       z@
r@                  rts
cv@                 clr       cs_i,u
sl@                 ldb       cs_i,u
                    cmpb      KV_nseg,u
                    bhs       r@
                    lbsr      seg_ptr
                    ldd       #DISP
                    subd      KV_dn,u
                    std       to_max,u
                    leay      KV_dtxt,u
                    ldd       KV_dn,u
                    leay      d,y
                    ldb       SG_NT,x
                    leax      SG_T,x
                    lbsr      text_out
                    cmpd      #0
                    blt       r@
                    std       KV_tmp,u
                    lda       cs_i,u
                    cmpa      KV_focus,u
                    bne       a1@
                    ldd       KV_dn,u
                    std       KV_dcur,u
                    lda       #2
                    bra       a2@
a1@                 lda       #1
a2@                 leax      KV_dattr,u
                    pshs      a
                    ldd       KV_dn,u
                    leax      d,x
                    puls      a
                    ldy       KV_tmp,u
                    beq       a4@
a3@                 sta       ,x+
                    leay      -1,y
                    bne       a3@
a4@                 ldd       KV_dn,u
                    addd      KV_tmp,u
                    std       KV_dn,u
                    inc       cs_i,u
                    bra       sl@

                    include   kktab.inc
