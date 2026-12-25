; Hibernation, resuming (overlay module 9): see hibernate.s.

        .include "geos.inc"
        .include "hw.inc"
        .include "kcalls.inc"

        .import uciPresent, Begin, Put, Simple, cmdLen, dmaCmd, DmaGo, OvlCall
.if MACHINE = 64
        .import Resume, hibBank
.endif
        .import guHibOld, guSafe

HIB_RAM         = 19
HIB_SCRATCH     = 20
SYS_BANK        = 1
HEADER          = $0400
cmdBuf          = $9F70         ; (writeback.s's: its Begin, Put, Simple)
TARGET_DOS      = $01
DOS_OPEN        = $02
DOS_CLOSE       = $03
DOS_SEEK        = $06
DOS_DELETE      = $09
DOS_RENAME      = $0A
DOS_CD          = $11
DOS_LOAD_REU    = $21
DOS_SAVE_REU    = $22
BUF             = $4000         ; cold start: free (TEXT of mount.s)

        .segment "OVL9"

        jmp HibResume           ; entry 0

        .include "hibshared.inc"

; HibResume: from the cold start ($01 = $35, after the mounts). Returns
; when nothing is resumed.
HibResume:
        lda uciPresent
        beq @end
        bit guSafe              ; a safe start: none (safe.s)
        bmi @end
        lda #$7F                ; C= held: start fresh
        sta $DC00
        lda $DC01
        and #$20
        beq @end
        jsr HomeCD
        bne @end
        lda #DOS_OPEN
        ldx #$01                ; read
        jsr NameCmd
        bne @end
        jsr CheckFile           ; (oldBuild 0: the module fresh from the REU)
        bne @close
        lda BUF+$309            ; the tasks saved (header + 8 to + 12: the
        beq @close              ; parts' sizes, HP)
        cmp #9
        bcs @close
        ldx #HP_LEN - 1
@hp:    lda BUF+$308,x
        sta HP,x
        dex
        bpl @hp
.if MACHINE = 64
        lda HP
        clc
        adc #HIB_RAM
        sta hibBank             ; Resume: the saved task's RAM
.endif
        lda #DOS_LOAD_REU       ; (module 115)
        jsr Parts
        txa
        bne @fail
        lda #DOS_CLOSE
        jsr Begin
        jsr Simple
        lda #DOS_DELETE         ; used once: an old state never comes back
        ldx #0
        jsr NameCmd
.if MACHINE = 64
        jmp Resume
.else
        sei
        lda HP                  ; (the saved task: scratch, still there)
        jsr OvlCall             ; (task128.s SnapIn: no return)
        .byte 178, 3
.endif
@fail:  sta oldBuild             ; ($80 from Parts: another split, as
@close: lda #DOS_CLOSE          ; another build's; an error below $80 not)
        jsr Begin
        jsr Simple
        jsr SetAside
@end:   rts
Parts:  jsr OvlCall             ; (module 115: every part; X = 0 or an
        .byte 115, 0            ; error)

; SetAside: another build's session (oldBuild, CheckFile) set aside as
; HIBERNAT.OLD, an older one replaced; the desktop says so (guHibOld;
; issue #24: upgrades, the user's decision of 2026-12-05).
SetAside:
        bit oldBuild
        bpl @end
        lda #DOS_DELETE
        jsr Begin
        jsr OldName
        jsr Simple
        lda #DOS_RENAME
        jsr Begin
        ldx #0
@hn:    lda hibName,x
        jsr Put
        inx
        cmp #0
        bne @hn
        jsr OldName
        jsr Simple
        bne @end
        lda #$80
        sta guHibOld
@end:   rts

; Build: Z set when the file's build ID (BUF+$306) is r2 (Fingerprint);
; else oldBuild $80 (Z clear).
Build:  lda BUF+$306
        cmp r2L
        bne @no
        lda BUF+$307
        cmp r2H
        beq @r
@no:    lda #$80
        sta oldBuild
@r:     rts

OldName:                        ; (hibName with "OLD" for "BIN")
        ldx #0
@c:     lda hibName,x
        beq @r
        cpx #9
        bcc :+
        lda oldExt - 9,x
:       jsr Put
        inx
        bne @c
@r:     rts
oldExt: .byte "OLD"
oldBuild:       .byte 0         ; CheckFile: $80 the file is GeoUltra's, of
                                ; another build

; CheckFile: Z set when the file's header has the signature and this
; kernal's fingerprint, and its mount table ($01:0100-$03FF: per drive
; type, bank and tracks, the image paths, the home path) is the one just
; mounted.
CheckFile:
        lda #DOS_SEEK           ; bank 1 of the file from $0100
        jsr Begin
        lda #0
        ldx #1
        jsr PutLong
        jsr Simple
        bne @end
        lda #DOS_LOAD_REU       ; $0400 bytes to the scratch bank at $0100
        jsr Begin
        lda #HIB_SCRATCH
        ldx #1
        jsr PutLong
        lda #0
        ldx #4
        jsr PutLong
        jsr Simple
        bne @end
        lda #HIB_SCRATCH        ; the file's $0100-$04FF -> BUF
        ldx #4
        ldy #0
        jsr PageDma
        lda #SYS_BANK           ; the current $0100-$03FF -> BUF+$400
        ldx #3
        ldy #4
        jsr PageDma
        jsr Fingerprint
        ldx #5
@sig:   lda BUF+$300,x
        cmp signature,x
        bne @end
        dex
        bpl @sig
        jsr Build
        bne @end
        ldx #$20                ; per slot: type, bank, tracks (not the
@slot:  ldy #3                  ; flags, which change in a session)
@entry: lda BUF,x
        cmp BUF+$400,x
        bne @end
        inx
        dey
        bne @entry
        txa
        clc
        adc #29
        tax
        bpl @slot               ; ($20, $40, $60 and $80 done at $A0)
        ldx #0                  ; the image paths and the home path
@path:  lda BUF+$100,x
        cmp BUF+$500,x
        bne @end
        cpx #32
        bcs @next
        lda BUF+$200,x
        cmp BUF+$600,x
        bne @end
@next:  inx
        bne @path
@end:   rts

; PageDma: X pages from bank A at $0100 to BUF + Y pages.
PageDma:
        sta reuAddr+2
        stx reuLen+1
        tya
        clc
        adc #>BUF
        sta reuC64+1
        lda #0
        sta reuC64
        sta reuAddr
        sta reuLen
        sta reuCtrl
        lda #1
        sta reuAddr+1
        lda #REU_FETCH
        REU_RUN
        rts

