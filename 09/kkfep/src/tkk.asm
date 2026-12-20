* tkk.asm: tkk, the tiny kana-kanji engine for the 6809 (steps of tools/kkdic/src/tkk.c)
* position independent, U = data area (tkkdat.inc); entries +0 init +3 key +6 busy +9 disp
                    pragma    autobranchlength
                    include   tkkdat.inc

K_U                 equ       $06
K_XTU               equ       $23
K_N                 equ       $53
K_CHO               equ       $54
K_VU                equ       $55
K_LAST              equ       $55
KT_KATA             equ       $7F
TT_ROW              equ       $10
TT_GLIDE            equ       $20
MAXY                equ       32
DMAX                equ       15
OUTSZ               equ       80
DISP                equ       128
KK_ENTER            equ       $100
KK_BS               equ       $101
KK_ESC              equ       $102
KK_LEFT             equ       $103
KK_RIGHT            equ       $104
KK_UP               equ       $105
KK_DOWN             equ       $106
KK_F6               equ       $108
KK_F7               equ       $109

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

is_char             tsta
                    bne       n@
                    cmpb      #$21
                    blo       n@
                    cmpb      #$7E
                    bls       y@
                    cmpb      #$A1
                    blo       n@
                    cmpb      #$DF
                    bhi       n@
y@                  andcc     #$FE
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

ydist               tfr       y,d
                    pshs      u
                    subd      ,s++
                    rts

vowel               leax      vw@,pcr
                    clrb
l@                  cmpa      b,x
                    beq       f@
                    incb
                    cmpb      #5
                    blo       l@
                    orcc      #1
                    rts
f@                  andcc     #$FE
                    rts
vw@                 fcc       "aiueo"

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
                    bra       cpyb
x@                  puls      b,pc

y_putk              sta       KV_tmp,u
                    leax      KV_tmp,u
                    ldb       #1
                    bra       y_put

y_put2              std       KV_tmp,u
                    leax      KV_tmp,u
                    ldb       #2
                    bra       y_put

y_putfw             tfr       a,b
                    leax      TK_fw,pcr
                    subb      #$20
                    abx
                    ldb       ,x
                    cmpa      #'0
                    blo       p@
                    cmpa      #'9
                    bls       a@
                    anda      #$DF
                    cmpa      #'A
                    blo       p@
                    cmpa      #'Z
                    bls       a@
p@                  lda       #$81
                    bra       y_put2
a@                  lda       #$82
                    bra       y_put2

roma_shift          dec       KV_nroma,u
                    leax      KV_roma+1,u
                    leay      KV_roma,u
                    ldb       #3
                    bra       cpyb

kcmp                ldx       rl_k,u
                    leay      KV_roma,u
l@                  tstb
                    beq       x@
                    lda       ,x+
                    anda      #$7F
                    cmpa      ,y+
                    bne       x@
                    decb
                    bra       l@
x@                  rts

roma_look           clr       rl_pfx,u
                    leax      TK_roma,pcr
e@                  lda       ,x
                    lbeq      nf@
                    stx       rl_k,u
                    clrb
k@                  lda       b,x
                    incb
                    tsta
                    bpl       k@
                    stb       rl_kl,u
                    abx
                    lda       ,x+
                    sta       rl_t,u
                    stx       rl_d,u
                    cmpa      #TT_ROW
                    blo       s1@
                    beq       s5@
                    lda       #1
                    bra       s1@
s5@                 lda       #5
s1@                 sta       rl_sz,u
                    ldb       KV_nroma,u
                    cmpb      rl_kl,u
                    bhi       lg@
                    bsr       kcmp
                    bne       nx@
                    ldb       KV_nroma,u
                    cmpb      rl_kl,u
                    bne       pf@
                    lda       rl_t,u
                    cmpa      #TT_ROW
                    bhs       pf@
                    ldx       rl_d,u
                    ldb       rl_t,u
                    andcc     #$FE
                    rts
pf@                 inc       rl_pfx,u
                    bra       nx@
lg@                 decb
                    cmpb      rl_kl,u
                    bne       nx@
                    lda       rl_t,u
                    cmpa      #TT_ROW
                    blo       nx@
                    bsr       kcmp
                    bne       nx@
                    ldb       rl_kl,u
                    leay      KV_roma,u
                    lda       b,y
                    lbsr      vowel
                    bcs       nx@
                    ldx       rl_d,u
                    lda       rl_t,u
                    cmpa      #TT_ROW
                    bne       gl@
                    lda       b,x
                    beq       nx@
                    sta       rl_o,u
                    leax      rl_o,u
                    ldb       #1
                    andcc     #$FE
                    rts
gl@                 lda       ,x
                    sta       rl_o,u
                    lda       rl_t,u
                    suba      #TT_GLIDE
                    leay      TK_set,pcr
                    leay      a,y
                    lda       b,y
                    sta       rl_o+1,u
                    leax      rl_o,u
                    ldb       #1
                    tsta
                    beq       g1@
                    incb
g1@                 andcc     #$FE
                    rts
nx@                 ldx       rl_d,u
                    ldb       rl_sz,u
                    abx
                    lbra      e@
nf@                 orcc      #1
                    rts

roma_feed           ldb       KV_nroma,u
                    cmpb      #4
                    blo       a@
                    pshs      a
                    lda       KV_roma,u
                    lbsr      y_putfw
                    lbsr      roma_shift
                    puls      a
a@                  ldb       KV_nroma,u
                    leax      KV_roma,u
                    sta       b,x
                    inc       KV_nroma,u
l@                  tst       KV_nroma,u
                    beq       x@
                    lbsr      roma_look
                    bcs       n@
                    lbsr      y_put
                    clr       KV_nroma,u
x@                  rts
n@                  tst       rl_pfx,u
                    bne       x@
                    lda       KV_roma,u
                    ldb       KV_nroma,u
                    cmpb      #2
                    blo       f@
                    cmpa      KV_roma+1,u
                    bne       nn@
                    cmpa      #'b
                    blo       nn@
                    cmpa      #'z
                    bhi       nn@
                    cmpa      #'n
                    beq       nn@
                    lbsr      vowel
                    bcc       nn@
                    lda       #K_XTU
                    lbsr      y_putk
                    bra       sh@
nn@                 lda       KV_roma,u
                    cmpa      #'n
                    bne       f@
                    lda       #K_N
                    lbsr      y_putk
                    bra       sh@
f@                  lda       KV_roma,u
                    lbsr      y_putfw
sh@                 lbsr      roma_shift
                    bra       l@

roma_flush          tst       KV_nroma,u
                    beq       x@
                    lda       KV_roma,u
                    cmpa      #'n
                    bne       f@
                    lda       #K_N
                    lbsr      y_putk
                    bra       s@
f@                  lbsr      y_putfw
s@                  lbsr      roma_shift
                    bra       roma_flush
x@                  rts

ch_feed             tst       KV_alpha,u
                    bne       al@
                    cmpa      #'A
                    blo       r@
                    cmpa      #'Z
                    bhi       r@
                    pshs      a
                    bsr       roma_flush
                    puls      a
                    inc       KV_alpha,u
al@                 lbra      y_putfw
r@                  lbra      roma_feed

voice               cmpb      #1
                    bne       h@
                    cmpa      #K_U
                    bne       v1@
                    lda       #K_VU
                    rts
v1@                 cmpa      #$0B
                    blo       h@
                    cmpa      #$1D
                    bhi       v2@
                    bita      #1
                    beq       h@
                    inca
                    rts
v2@                 leay      vt@,pcr
                    bsr       inl
                    bne       h@
                    inca
                    rts
h@                  leay      vh@,pcr
                    bsr       inl
                    bne       z@
                    pshs      b
                    adda      ,s+
                    rts
z@                  clra
                    rts
vt@                 fcb       $1F,$21,$24,$26,$28
vh@                 fcb       $2F,$32,$35,$38,$3B

inl                 pshs      b
                    ldb       #5
l@                  cmpa      ,y+
                    beq       x@
                    decb
                    bne       l@
                    andcc     #$FB
x@                  puls      b,pc

hk_feed             cmpa      #$DE
                    blo       k@
                    suba      #$DD
                    sta       hk_m,u
                    ldb       KV_ny,u
                    beq       v0@
                    leax      KV_ybuf,u
                    decb
                    abx
                    lda       ,x
                    lbsr      is_kana
                    bcs       v0@
                    ldb       hk_m,u
                    bsr       voice
                    tsta
                    beq       v0@
                    sta       ,x
                    rts
v0@                 ldb       hk_m,u
                    addb      #$49
                    lda       #$81
                    lbra      y_put2
k@                  suba      #$A1
                    leax      TK_hk,pcr
                    ldb       a,x
                    beq       p@
                    tfr       b,a
                    lbra      y_putk
p@                  leax      TK_hkp,pcr
                    ldb       a,x
                    lda       #$81
                    lbra      y_put2

feed                tfr       b,a
                    cmpa      #$A1
                    bhs       hk_feed
                    bra       ch_feed

text_out            stb       to_n,u
                    clr       to_kc,u
l@                  tst       to_n,u
                    beq       x@
                    lda       ,x+
                    dec       to_n,u
                    cmpa      #KT_KATA
                    bne       k@
                    tst       to_n,u
                    beq       x@
                    ldb       ,x+
                    stb       to_kc,u
                    dec       to_n,u
                    bra       l@
k@                  lbsr      is_kana
                    bcs       s@
                    ldb       to_kc,u
                    beq       h0@
                    dec       to_kc,u
h0@                 cmpa      #K_CHO
                    bne       h1@
                    ldd       #$815B
                    bra       p@
h1@                 cmpa      #K_VU
                    bne       h2@
                    ldd       #$8394
                    bra       p@
h2@                 tstb
                    beq       hi@
                    tfr       a,b
                    addb      #$3F
                    cmpb      #$7F
                    blo       h3@
                    incb
h3@                 lda       #$83
                    bra       p@
hi@                 tfr       a,b
                    addb      #$9E
                    lda       #$82
                    bra       p@
s@                  tst       to_n,u
                    beq       x@
                    ldb       ,x+
                    dec       to_n,u
p@                  pshs      d
                    tfr       y,d
                    addd      #2
                    cmpd      to_end,u
                    puls      d
                    bhi       x@
                    std       ,y++
                    bra       l@
x@                  rts

out_put             pshs      b
                    leay      KV_out+OUTSZ,u
                    sty       to_end,u
                    ldd       KV_nout,u
                    leay      KV_out,u
                    leay      d,y
                    puls      b
                    lbsr      text_out
                    lbsr      ydist
                    subd      #KV_out
                    std       KV_nout,u
                    rts

run_len             leax      KV_ybuf,u
                    clrb
                    lda       ,x
                    lbsr      is_kana
                    bcs       nk@
k@                  cmpb      KV_ny,u
                    bhs       x@
                    lda       b,x
                    lbsr      is_kana
                    bcs       x@
                    incb
                    bra       k@
nk@                 cmpb      KV_ny,u
                    bhs       x@
                    lda       b,x
                    lbsr      is_kana
                    bcc       x@
                    addb      #2
                    bra       nk@
x@                  rts

cand_ptr            leax      KV_cb,u
l@                  tsta
                    beq       x@
                    ldb       ,x
                    incb
                    abx
                    deca
                    bra       l@
x@                  rts

cand_add            stb       ca_n,u
                    sta       ca_lim,u
                    stx       ca_t,u
                    leay      KV_cb,u
                    clr       ca_i,u
l@                  lda       ca_i,u
                    cmpa      KV_nc,u
                    bhs       ad@
                    lda       ,y
                    cmpa      ca_n,u
                    bne       nx@
                    pshs      y
                    leay      1,y
                    ldx       ca_t,u
                    ldb       ca_n,u
                    lbsr      cmpn
                    puls      y
                    bne       nx@
                    lda       ca_i,u
                    andcc     #$FE
                    rts
nx@                 ldb       ,y
                    incb
                    leay      b,y
                    inc       ca_i,u
                    bra       l@
ad@                 ldb       ca_n,u
                    clra
                    addd      #1
                    addb      KV_ncb,u
                    adca      #0
                    pshs      d
                    clra
                    ldb       ca_lim,u
                    cmpd      ,s++
                    blo       nr@
                    ldb       ca_n,u
                    stb       ,y+
                    ldx       ca_t,u
                    lbsr      cpyb
                    ldb       ca_n,u
                    incb
                    addb      KV_ncb,u
                    stb       KV_ncb,u
                    lda       KV_nc,u
                    inc       KV_nc,u
                    andcc     #$FE
                    rts
nr@                 orcc      #1
                    rts

ycmp                pshs      d
l@                  tst       ,s
                    beq       e@
                    tst       1,s
                    beq       g@
                    lda       ,x+
                    cmpa      ,y+
                    bne       x@
                    dec       ,s
                    dec       1,s
                    bra       l@
e@                  clra
                    cmpa      1,s
                    bra       x@
g@                  lda       #1
                    cmpa      #0
x@                  leas      2,s
                    rts

k4c                 leay      df_key,u
                    ldb       #4
l@                  lda       ,x+
                    cmpa      ,y+
                    bne       x@
                    decb
                    bne       l@
x@                  rts

last_le             pshs      b
                    clra
l@                  inca
                    cmpa      ,s
                    bhs       d@
                    leax      4,x
                    pshs      a,x
                    bsr       k4c
                    puls      a,x
                    bls       l@
d@                  deca
                    puls      b,pc

blk_for             ldx       df_r,u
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
                    ldx       KV_top,u
                    ldb       KV_nidx,u
                    bsr       last_le
                    inca
                    pshs      a
                    deca
                    clrb
                    lsra
                    rorb
                    lsra
                    rorb
                    std       df_i,u
                    ldd       KV_nblk,u
                    subd      df_i,u
                    cmpd      #64
                    bls       c@
                    ldb       #64
c@                  puls      a
                    pshs      b
                    tfr       a,b
                    clra
                    jsr       [KV_sec,u]
                    puls      b
                    bcs       x@
                    bsr       last_le
                    tfr       a,b
                    clra
                    addd      df_i,u
                    std       df_i,u
r@                  ldd       df_i,u
                    addd      #1
                    addb      KV_nidx,u
                    adca      #0
                    jsr       [KV_sec,u]
                    bcs       x@
                    ldd       df_i,u
                    beq       x@
                    pshs      x
                    lda       ,x+
                    anda      #15
                    ldy       df_r,u
                    ldb       df_n,u
                    lbsr      ycmp
                    puls      x
                    bls       x0@
                    ldd       df_i,u
                    subd      #1
                    std       df_i,u
                    bra       r@
x0@                 andcc     #$FE
x@                  rts

rec_next            lda       ,x+
                    tfr       a,b
                    andb      #15
                    lsra
                    lsra
                    lsra
                    lsra
                    leay      df_cur,u
                    leay      a,y
                    pshs      a,b
                    lbsr      cpyb
                    puls      a,b
                    pshs      a
                    addb      ,s+
                    rts

cand_skip           ldb       ,x+
                    beq       x@
l@                  lda       ,x+
                    leax      a,x
                    decb
                    bne       l@
x@                  rts

dic_find            stx       df_r,u
                    sta       df_n,u
                    lbsr      blk_for
                    bcs       x@
l@                  tst       ,x
                    beq       n@
                    bsr       rec_next
                    pshs      x
                    tfr       b,a
                    leax      df_cur,u
                    ldy       df_r,u
                    ldb       df_n,u
                    lbsr      ycmp
                    puls      x
                    beq       f@
                    bhi       n@
                    bsr       cand_skip
                    bra       l@
f@                  ldb       ,x+
                    andcc     #$FE
                    rts
n@                  orcc      #1
x@                  rts

dic_long            stx       df_r,u
                    sta       df_n,u
                    clr       df_best,u
l@                  lda       df_n,u
                    cmpa      df_best,u
                    bls       x@
                    lbsr      blk_for
                    bcs       x@
                    stx       df_b,u
s@                  tst       ,x
                    beq       c@
                    bsr       rec_next
                    stb       KV_tmp,u
                    pshs      x
                    tfr       b,a
                    leax      df_cur,u
                    ldy       df_r,u
                    ldb       df_n,u
                    lbsr      ycmp
                    bhi       c0@
                    ldb       KV_tmp,u
                    cmpb      df_best,u
                    bls       s1@
                    leax      df_cur,u
                    ldy       df_r,u
                    lbsr      cmpn
                    bne       s1@
                    ldb       KV_tmp,u
                    stb       df_best,u
s1@                 puls      x
                    bsr       cand_skip
                    bra       s@
c0@                 puls      x
c@                  ldx       df_b,u
                    ldb       ,x+
                    andb      #15
                    stb       KV_tmp,u
                    ldy       df_r,u
                    clra
c1@                 cmpa      KV_tmp,u
                    bhs       c2@
                    cmpa      df_n,u
                    bhs       c2@
                    ldb       a,x
                    cmpb      a,y
                    bne       c2@
                    inca
                    bra       c1@
c2@                 cmpa      KV_tmp,u
                    bne       c3@
                    deca
c3@                 sta       df_n,u
                    ldd       df_i,u
                    bne       l@
x@                  lda       df_best,u
                    rts

lrn_rec             leay      KV_lrn,u
                    clra
                    leay      d,y
                    rts

rec_size            ldb       ,y
                    leax      b,y
                    ldb       1,x
                    addb      ,y
                    addb      #2
                    rts

lrn_eqy             lda       ,y
                    cmpa      KV_len,u
                    bne       x@
                    pshs      y
                    leay      1,y
                    leax      KV_ybuf,u
                    ldb       KV_len,u
                    lbsr      cmpn
                    puls      y
x@                  rts

lrn_txt             ldb       ,y
                    leax      b,y
                    leax      1,x
                    ldb       ,x+
                    rts

learn_add           ldb       ,x+
                    stb       la_nt,u
                    stx       la_t,u
                    addb      KV_len,u
                    addb      #2
                    stb       la_sz,u
                    clr       la_q,u
f@                  ldb       la_q,u
                    cmpb      KV_nlrn,u
                    bhs       t@
                    bsr       lrn_rec
                    bsr       rec_size
                    stb       KV_tmp,u
                    bsr       lrn_eqy
                    bne       n@
                    bsr       lrn_txt
                    cmpb      la_nt,u
                    bne       n@
                    pshs      y
                    tfr       x,y
                    ldx       la_t,u
                    lbsr      cmpn
                    puls      y
                    bne       n@
                    ldb       KV_nlrn,u
                    subb      la_q,u
                    subb      KV_tmp,u
                    pshs      b
                    tfr       y,x
                    ldb       KV_tmp,u
                    abx
                    puls      b
                    lbsr      cpyb
                    ldb       KV_nlrn,u
                    subb      KV_tmp,u
                    stb       KV_nlrn,u
                    bra       t@
n@                  ldb       la_q,u
                    addb      KV_tmp,u
                    stb       la_q,u
                    bra       f@
t@                  clr       la_q,u
t1@                 ldb       la_q,u
                    cmpb      KV_nlrn,u
                    bhs       t2@
                    bsr       lrn_rec
                    bsr       rec_size
                    clra
                    addb      la_q,u
                    adca      #0
                    std       KV_tmp,u
                    ldb       la_sz,u
                    clra
                    addd      KV_tmp,u
                    cmpd      #255
                    bhi       t2@
                    ldb       KV_tmp+1,u
                    stb       la_q,u
                    bra       t1@
t2@                 ldb       la_q,u
                    stb       KV_nlrn,u
                    leax      KV_lrn,u
                    clra
                    leax      d,x
                    tfr       x,y
                    ldb       la_sz,u
                    leay      d,y
                    ldb       KV_nlrn,u
                    beq       w@
c@                  lda       ,-x
                    sta       ,-y
                    decb
                    bne       c@
w@                  leay      KV_lrn,u
                    lda       KV_len,u
                    sta       ,y+
                    leax      KV_ybuf,u
                    ldb       KV_len,u
                    lbsr      cpyb
                    ldb       la_nt,u
                    stb       ,y+
                    ldx       la_t,u
                    lbsr      cpyb
                    ldb       KV_nlrn,u
                    addb      la_sz,u
                    stb       KV_nlrn,u
                    rts

build               clr       KV_nc,u
                    clr       KV_ncb,u
                    clr       KV_sel,u
                    lda       KV_ybuf,u
                    lbsr      is_kana
                    lbcs      nk@
                    clr       bu_cnt,u
                    lda       KV_len,u
                    cmpa      #DMAX
                    bhi       l0@
                    leax      KV_ybuf,u
                    lbsr      dic_find
                    bcs       l0@
                    stb       bu_cnt,u
                    stx       bu_p,u
l0@                 lda       KV_len,u
                    lsla
                    nega
                    adda      #250
                    sta       bu_lim,u
                    clr       la_q,u
lr@                 ldb       la_q,u
                    cmpb      KV_nlrn,u
                    bhs       ld@
                    lbsr      lrn_rec
                    lbsr      rec_size
                    addb      la_q,u
                    stb       la_q,u
                    lbsr      lrn_eqy
                    bne       lr@
                    lbsr      lrn_txt
                    lda       bu_lim,u
                    lbsr      cand_add
                    bcs       hk@
                    bra       lr@
ld@                 ldx       bu_p,u
it@                 tst       bu_cnt,u
                    beq       hk@
                    ldb       ,x+
                    stb       bu_len,u
                    stx       bu_p,u
                    tstb
                    bne       t@
                    leax      KV_ybuf,u
                    ldb       KV_len,u
t@                  lda       bu_lim,u
                    lbsr      cand_add
                    bcs       hk@
                    ldx       bu_p,u
                    ldb       bu_len,u
                    abx
                    dec       bu_cnt,u
                    bra       it@
hk@                 leax      KV_ybuf,u
                    ldb       KV_len,u
                    lda       #255
                    lbsr      cand_add
                    sta       KV_ih,u
                    leay      kbuf,u
                    lda       #KT_KATA
                    ldb       KV_len,u
                    std       ,y++
                    leax      KV_ybuf,u
                    lbsr      cpyb
                    leax      kbuf,u
                    ldb       KV_len,u
                    addb      #2
                    lda       #255
                    lbsr      cand_add
                    sta       KV_ik,u
                    rts
nk@                 leax      KV_ybuf,u
                    ldb       KV_len,u
                    lda       #255
                    lbsr      cand_add
                    sta       KV_ih,u
                    sta       KV_ik,u
                    rts

conv_start          lda       #1
                    sta       KV_conv,u
                    lbsr      run_len
                    stb       KV_len,u
                    ldd       KV_key,u
                    cmpd      #$20
                    bne       b@
                    lda       KV_ybuf,u
                    lbsr      is_kana
                    bcs       b@
                    lda       KV_len,u
                    cmpa      #DMAX
                    bls       l@
                    lda       #DMAX
l@                  leax      KV_ybuf,u
                    lbsr      dic_long
                    tsta
                    beq       b@
                    sta       KV_len,u
b@                  lbsr      build
                    ldd       KV_key,u
                    cmpd      #KK_F6
                    bne       b1@
                    lda       KV_ih,u
                    sta       KV_sel,u
                    rts
b1@                 cmpd      #KK_F7
                    bne       x@
                    lda       KV_ik,u
                    sta       KV_sel,u
x@                  rts

commit_seg          lda       KV_sel,u
                    lbsr      cand_ptr
                    tst       KV_sel,u
                    beq       o@
                    lda       KV_ybuf,u
                    lbsr      is_kana
                    bcs       o@
                    lda       KV_len,u
                    cmpa      #DMAX
                    bhi       o@
                    pshs      x
                    lbsr      learn_add
                    puls      x
o@                  ldb       ,x+
                    lbsr      out_put
                    ldb       KV_ny,u
                    subb      KV_len,u
                    stb       KV_ny,u
                    leax      KV_ybuf,u
                    lda       KV_len,u
                    leax      a,x
                    leay      KV_ybuf,u
                    lbsr      cpyb
                    clr       KV_conv,u
                    rts

y_bs                leax      KV_ybuf,u
                    clrb
                    clr       bs_last,u
l@                  cmpb      KV_ny,u
                    bhs       x@
                    stb       bs_last,u
                    lda       b,x
                    incb
                    lbsr      is_kana
                    bcc       l@
                    incb
                    bra       l@
x@                  lda       bs_last,u
                    sta       KV_ny,u
                    rts

key_input           lbsr      kke_busy
                    bne       bz@
                    clr       KV_alpha,u
                    ldd       KV_key,u
                    lbsr      is_char
                    bcs       r0@
                    lbsr      feed
                    bra       r1@
r0@                 ldd       #0
                    rts
bz@                 ldd       KV_key,u
                    lbsr      is_char
                    bcs       nc@
                    cmpb      #$A1
                    blo       ch@
                    lbsr      roma_flush
                    ldb       KV_key+1,u
ch@                 lbsr      feed
r1@                 ldd       #1
                    rts
nc@                 cmpd      #$20
                    beq       cv@
                    cmpd      #KK_F6
                    beq       cv@
                    cmpd      #KK_F7
                    beq       cv@
                    cmpd      #KK_ENTER
                    beq       en@
                    cmpd      #KK_BS
                    beq       bs@
                    cmpd      #KK_ESC
                    beq       es@
                    bra       r1@
cv@                 lbsr      roma_flush
                    tst       KV_ny,u
                    beq       r1@
                    lbsr      conv_start
                    bra       r1@
en@                 lbsr      roma_flush
                    leax      KV_ybuf,u
                    ldb       KV_ny,u
                    lbsr      out_put
es@                 clr       KV_nroma,u
                    clr       KV_ny,u
                    clr       KV_conv,u
                    bra       r1@
bs@                 tst       KV_nroma,u
                    beq       b1@
                    dec       KV_nroma,u
                    bra       r1@
b1@                 lbsr      y_bs
                    bra       r1@

kke_key             std       KV_key,u
                    tst       KV_conv,u
                    lbeq      key_input
                    lbsr      is_char
                    bcs       k@
                    lbsr      commit_seg
                    lbra      key_input
k@                  ldd       KV_key,u
                    cmpd      #$20
                    beq       nx@
                    cmpd      #KK_DOWN
                    beq       nx@
                    cmpd      #KK_UP
                    beq       up@
                    cmpd      #KK_LEFT
                    beq       lf@
                    cmpd      #KK_RIGHT
                    beq       rt@
                    cmpd      #KK_ENTER
                    beq       en@
                    cmpd      #KK_BS
                    beq       es@
                    cmpd      #KK_ESC
                    beq       es@
                    cmpd      #KK_F6
                    beq       f6@
                    cmpd      #KK_F7
                    beq       f7@
r1@                 ldd       #1
                    rts
nx@                 inc       KV_sel,u
                    lda       KV_sel,u
                    cmpa      KV_nc,u
                    blo       r1@
                    clr       KV_sel,u
                    bra       r1@
up@                 lda       KV_sel,u
                    bne       u1@
                    lda       KV_nc,u
u1@                 deca
                    sta       KV_sel,u
                    bra       r1@
lf@                 lda       KV_ybuf,u
                    lbsr      is_kana
                    bcs       r1@
                    lda       KV_len,u
                    cmpa      #1
                    bls       r1@
                    dec       KV_len,u
                    lbsr      build
                    bra       r1@
rt@                 lda       KV_ybuf,u
                    lbsr      is_kana
                    bcs       r1@
                    lbsr      run_len
                    cmpb      KV_len,u
                    bls       r1@
                    inc       KV_len,u
                    lbsr      build
                    bra       r1@
en@                 lbsr      commit_seg
                    bra       r1@
es@                 clr       KV_conv,u
                    bra       r1@
f6@                 lda       KV_ih,u
                    bra       f@
f7@                 lda       KV_ik,u
f@                  sta       KV_sel,u
                    bra       r1@

kke_disp            leay      KV_dtxt+DISP,u
                    sty       to_end,u
                    leay      KV_dtxt,u
                    tst       KV_conv,u
                    bne       cv@
                    leax      KV_ybuf,u
                    ldb       KV_ny,u
                    lbsr      text_out
                    ldb       KV_nroma,u
                    leax      KV_roma,u
r@                  tstb
                    beq       e@
                    cmpy      to_end,u
                    bhs       e@
                    lda       ,x+
                    sta       ,y+
                    decb
                    bra       r@
e@                  lbsr      ydist
                    subd      #KV_dtxt
                    std       KV_dn,u
                    std       KV_dcur,u
                    clr       KV_dsep,u
                    rts
cv@                 lda       KV_sel,u
                    lbsr      cand_ptr
                    ldb       ,x+
                    lbsr      text_out
                    lbsr      ydist
                    subd      #KV_dtxt
                    stb       KV_dsep,u
                    ldd       #0
                    std       KV_dcur,u
                    leax      KV_ybuf,u
                    lda       KV_len,u
                    leax      a,x
                    ldb       KV_ny,u
                    subb      KV_len,u
                    lbsr      text_out
                    lbsr      ydist
                    subd      #KV_dtxt
                    std       KV_dn,u
                    rts

                    include   tkktab.inc
