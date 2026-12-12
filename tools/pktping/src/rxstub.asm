; packet driver receiver upcall for pktping (one buffer, polled by the C side)
.model small
.data
extrn _g_rx_buf:byte
extrn _g_rx_len:word
extrn _g_rx_full:word
.code
public rx_stub_
rx_stub_ proc far
        push    ds
        push    ax
        mov     ax, DGROUP
        mov     ds, ax
        pop     ax
        or      ax, ax
        jnz     second
        cmp     word ptr _g_rx_full, 0
        jne     drop
        cmp     cx, 1514
        ja      drop
        mov     _g_rx_len, cx
        push    ds
        pop     es
        mov     di, offset _g_rx_buf
        pop     ds
        retf
drop:   xor     di, di
        mov     es, di
        pop     ds
        retf
second: mov     word ptr _g_rx_full, 1
        pop     ds
        retf
rx_stub_ endp
end
