; m64demo.asm - M64 logo in PETSCII, 10 PRINT maze, sine-wave sprites, music  (64tass)
;
;   c64 watch m64demo.asm      edit the knobs below, save, watch it change
;
; Esc in c64 pview (or c64 stop) returns to BASIC.

;--- live-edit knobs -------------------------------------------------------

BORDER  = 0                     ; border color (0 black, 2 red, 6 blue, 14 light blue ...)
BACK    = 0                     ; background color
SPEEDX  = 2                     ; sprite snake speed, horizontal
SPEEDY  = 3                     ; ... and vertical
SPREAD  = 16                    ; distance between the balls on the path
MUSIC   = true                  ; play club64.sid (Mario64 / F4CG, 2018)

; colors of the 8 balls (sprite 0 ... 7), rim and highlight
BALLS   = [2, 8, 7, 5, 3, 14, 4, 10]
RIM     = 11
SHINE   = 1

; diagonal color wave through the maze (32 entries, repeats)
WAVE    = [6, 6, 6, 6, 6, 6, 11, 11, 4, 4, 14, 14, 3, 3, 14, 14, 4, 4, 11, 11, 6, 6, 6, 6, 6, 6, 0, 0, 0, 0, 6, 6]

; glint running over the white logo outline (64 entries, repeats)
GLINT   = [1] x 56 .. [15, 7, 13, 3, 3, 13, 7, 15]

; rainbow sweep for the text lines (32 entries, repeats)
RAINBOW = [1, 1, 7, 7, 13, 13, 3, 3, 14, 14, 4, 4, 10, 10, 8, 8, 7, 7, 1, 1, 15, 15, 12, 12, 15, 15, 1, 1, 7, 7, 1, 1]

;--- layout ----------------------------------------------------------------

LOGO_X  = 8                     ; logo position in characters
LOGO_Y  = 2
TEXT1_Y = 14
TEXT2_Y = 22

screen  = $0400
colram  = $d800

; the tune: a PSID v2 file, loaded at $e000 (under the KERNAL ROM), init $e000, play $e003
SID_FILE  = "club64.sid"
SID_LOAD  = $e000
SID_INIT  = $e000
SID_PLAY  = $e003
SID_SKIP  = $7c + 2             ; PSID v2 header + load address

; variables live in normal RAM (see the end): the player may use any zero page address

;--- BASIC start: 2026 SYS start --------------------------------------------

        * = $0801
        .word (+), 2026
        .null $9e, format("%d", start)
+       .word 0

        .align 64               ; sprite data must be 64-byte aligned (and below $1000,
        .include "data.inc"     ; where the VIC sees the character ROM in bank 0)
spr_ball = ball

;--- main ------------------------------------------------------------------

start   jsr init
main    lda #$fb                ; wait for the lower border: once per frame
-       cmp $d012
        bne -
        lda #BORDER
        sta $d020
        lda #BACK
        sta $d021
        .if MUSIC
        jsr music_play
        .endif
        jsr sprites
        jsr colors
        inc t
        jsr $ffe1               ; KERNAL STOP: Esc in c64 pview
        bne main

quit    lda #0                  ; back to a normal BASIC screen
        sta $d015
        ldx #$18                ; silence the SID
-       sta $d400,x
        dex
        bpl -
        lda #14
        sta $d020
        lda #6
        sta $d021
        lda #$93
        jmp $ffd2               ; clear screen, rts back to BASIC

;--- setup -----------------------------------------------------------------

init    lda #BORDER
        sta $d020
        lda #BACK
        sta $d021
        .if MUSIC
        jsr music_init
        .endif
        lda $d012               ; a different maze every run
        ora #1
        sta seed
        sta seed+1

        ldx #0                  ; 10 PRINT CHR$(205.5+RND(1)) ...
-       jsr maze
        sta screen,x
        jsr maze
        sta screen+$100,x
        jsr maze
        sta screen+$200,x
        jsr maze
        sta screen+$2e8,x
        inx
        bne -

        ldx #39                 ; text lines with an empty row above and below
-       lda #$20
        sta screen+(TEXT1_Y-1)*40,x
        sta screen+(TEXT1_Y+1)*40,x
        sta screen+(TEXT2_Y-1)*40,x
        sta screen+(TEXT2_Y+1)*40,x
        lda text1,x
        sta screen+TEXT1_Y*40,x
        lda text2,x
        sta screen+TEXT2_Y*40,x
        dex
        bpl -

        .for row := 0, row < LOGO_H, row += 1
        ldx #LOGO_W-1
-       lda logo_chars+row*LOGO_W,x
        sta screen+(LOGO_Y+row)*40+LOGO_X,x
        dex
        bpl -
        .next

        ldx #7                  ; sprites: shape, colors, multicolor, all on
-       lda #spr_ball/64
        sta screen+$3f8,x
        lda ballcol,x
        sta $d027,x
        dex
        bpl -
        lda #RIM
        sta $d025
        lda #SHINE
        sta $d026
        lda #$ff
        sta $d01c
        sta $d015
        lda #0
        sta $d017
        sta $d01d
        sta $d01b
        sta t

        jsr colors              ; both halves of the color RAM once
        inc t
        jmp colors

maze    lda seed                ; 16-bit Galois LFSR -> $4d or $4e (diagonals)
        asl a
        rol seed+1
        bcc +
        eor #$39
+       sta seed
        and #1
        clc
        adc #$4d
        rts

;--- music: the tune lives under the KERNAL ROM -----------------------------

music_init
        lda #<sid_data          ; copy the tune to $e000 (writes go to the RAM under the ROM)
        sta $fb
        lda #>sid_data
        sta $fc
        lda #<SID_LOAD
        sta $fd
        lda #>SID_LOAD
        sta $fe
        ldx #(len(sid_bin) + 255) / 256
        ldy #0
-       lda ($fb),y
        sta ($fd),y
        iny
        bne -
        inc $fc
        inc $fe
        dex
        bne -
        lda #0                  ; song 1
        ldx #<SID_INIT
        ldy #>SID_INIT
        bne music_call

music_play
        ldx #<SID_PLAY
        ldy #>SID_PLAY
music_call
        stx music_jsr+1
        sty music_jsr+2
        sei                     ; no IRQ while the KERNAL is switched out: its vector would be RAM
        ldx #$35                ; RAM at $e000, I/O stays on
        stx $01
music_jsr
        jsr SID_PLAY            ; (address patched above)
        lda #$37                ; KERNAL back
        sta $01
        cli
        rts

;--- sprites: a snake of 8 balls on a Lissajous path -----------------------

sprites lda tx
        clc
        adc #SPEEDX
        sta tx
        lda ty
        clc
        adc #SPEEDY
        sta ty
        lda #0
        sta msb
        ldx #7
-       txa                     ; sprite number * SPREAD = its place on the path
        .rept log(SPREAD)/log(2)
        asl a
        .endrept
        pha
        clc
        adc tx
        tay
        lda sinx,y
        clc
        adc #36                 ; x = 36 ... 291 (9 bits)
        sta xpos,x
        bcc +
        lda msb
        ora bitmask,x
        sta msb
+       pla
        clc
        adc ty
        tay
        lda siny,y
        sta ypos,x
        dex
        bpl -

        ldx #7
        ldy #14
-       lda xpos,x
        sta $d000,y
        lda ypos,x
        sta $d001,y
        dey
        dey
        dex
        bpl -
        lda msb
        sta $d010
        rts

;--- colors: maze wave, logo glint, text rainbow ---------------------------

; one stretch of a maze row: color = WAVE[t + row + x]
mazecol .macro row, x0, x1
        lda t
        clc
        adc #(\row + \x0) & 31
        and #31
        tax
        ldy #\x0
-       lda wave,x
        sta colram+\row*40,y
        inx
        iny
        cpy #\x1
        bne -
        .endmacro

; a whole row: skip the text bands, go around the logo
rowcol  .macro row
        .if (\row >= TEXT1_Y-1 && \row <= TEXT1_Y+1) || (\row >= TEXT2_Y-1 && \row <= TEXT2_Y+1)
        ; text band: colored below
        .elsif \row >= LOGO_Y && \row < LOGO_Y+LOGO_H
        #mazecol \row, 0, LOGO_X
        #mazecol \row, LOGO_X+LOGO_W, 40
        .else
        #mazecol \row, 0, 40
        .endif
        .endmacro

colors  lda t                   ; half of the maze per frame (it's 1000 cells)
        and #1
        bne colors_b
        .for row := 0, row < 13, row += 1
        #rowcol row
        .next
        jmp colors_fixed
colors_b
        .for row := 13, row < 25, row += 1
        #rowcol row
        .next

colors_fixed                    ; logo and text every frame
        .for row := 0, row < LOGO_H, row += 1
        lda t
        sec
        sbc #row                ; glint runs diagonally
        and #63
        tax
        ldy #0
-       lda logo_cols+row*LOGO_W,y
        cmp #1                  ; only the white outline glints
        bne +
        lda glint,x
+       sta colram+(LOGO_Y+row)*40+LOGO_X,y
        inx
        iny
        cpy #LOGO_W
        bne -
        .next

        lda t
        and #31
        tax
        ldy #0
-       lda rainbow,x
        sta colram+TEXT1_Y*40,y
        sta colram+TEXT2_Y*40,y
        inx
        iny
        cpy #40
        bne -
        rts

;--- tables ----------------------------------------------------------------

sinx    .byte round(127.5 + 127.5 * sin(rad(range(256) * 360.0 / 256)))
siny    .byte round(138 + 76 * sin(rad(range(256) * 360.0 / 256)))

wave    .byte WAVE, WAVE, WAVE[:8]          ; repeated, so index + 39 needs no wrap
glint   .byte GLINT, GLINT[:LOGO_W]
rainbow .byte RAINBOW, RAINBOW, RAINBOW[:8]
ballcol .byte BALLS
bitmask .byte 1, 2, 4, 8, 16, 32, 64, 128
xpos    .fill 8
ypos    .fill 8
seed    .word 0                 ; random generator
t       .byte 0                 ; frame counter
tx      .byte 0                 ; sprite path phases
ty      .byte 0
msb     .byte 0                 ; sprite x bit 8 collector

        .enc "screen"
text1   .text " ** c64 ultimate  -  live over wi-fi ** "
text2   .text " c64ctl by m64  -  github.com/m64github "
        .cerror len(text1) != 40 || len(text2) != 40, "text lines must be 40 characters"

        .if MUSIC
sid_bin = binary(SID_FILE, SID_SKIP)
sid_data
        .binary SID_FILE, SID_SKIP
        .endif
