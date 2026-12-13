; hello.asm - first test for the c64ctl build loop (64tass)
;
;   c64 asm hello.asm      build and run on the C64
;   c64 watch hello.asm    rebuild and run on every save
;
; Esc in pview (or c64 stop) returns to BASIC: the main loop calls the
; KERNAL STOP routine, which is where c64ctl's RUN/STOP hook lives.

        * = $0801
        .word (+), 2026                 ; BASIC: 2026 SYS start
        .null $9e, format("%d", start)
+       .word 0

start   lda #$93                        ; clear screen
        jsr $ffd2
        ldx #0
-       lda msg,x
        beq loop
        sta $0400 + 12*40 + 11,x        ; row 12, centered
        lda #1                          ; white
        sta $d800 + 12*40 + 11,x
        inx
        bne -

loop    lda #$80                        ; wait for raster line $80
-       cmp $d012
        bne -
        inc frame
        lda frame
        lsr a
        lsr a
        and #$0f
        sta $d020                       ; border cycles every 4 frames
-       lda $d012                       ; leave line $80, count once per frame
        cmp #$80
        beq -
        jsr $ffe1                       ; KERNAL STOP: Z=1 when RUN/STOP
        bne loop
        lda #14                         ; light blue border again
        sta $d020
        rts                             ; back to BASIC

frame   .byte 0

        .enc "screen"
msg     .text "hello from 64tass!"
        .byte 0
