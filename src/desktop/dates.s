; GeoUltra Desktop: a date in the format the user chose (SETTINGS.INI
; [system] dates=, the kernal's guDates; docs/design/LOCALISATION.md),
; for the detailed list (list.s), the Info box (infobox.s) and the clock
; (tooldraw.s). In the core: all three are in other overlays. Own code.

        .include "geos.inc"
        .include "desktop.inc"
        .include "texts.inc"

        .import TextNo, textBuf
        .export DateText, DateCh, DateNum, DateNum2, DateWord, DateEnd, TimeText
        .export dDay, dMon, dYear, dateBuf

GU_DATES        = $C0EE         ; the info block's guDates (info.s): 0
                                ; 12 Nov 1986, 1 12.11.1986, 2 1986-11-12,
                                ; 3 11/12/1986
GU_HOURS        = $C0F0         ; and guHours: 0 21:42, $80 9:42 pm
DATE_LEN        = 32            ; dateBuf: "Wed 11 Sept 2026  12:42 pm", its
                                ; zero and some room for other languages
CENTURY         = 80            ; a GEOS year from here on is 19yy

.ifdef DATES_SCR80                      ; (gush on the C128: in its 80-column part)
        .segment "SCR80"
.else
        .segment "CODE"
.endif

; DateText: the date dDay, dMon (1-12), dYear (0-99) added to dateBuf at
; Y (0 to start one). C set: the year in four digits, clear: in two (the
; format 1986-11-12 always has four). Y on; no zero after it (DateEnd).
; Destroys A, X, r0, r2L, textBuf.
DateText:
        ror dLong               ; (bit 7: four digits)
        ldx GU_DATES
        beq @word
        dex
        beq @dot
        dex
        beq @iso
        lda dMon                ; 11/12/1986
        jsr DateNum2
        lda #'/'
        jsr DateCh
        lda dDay
        jsr DateNum2
        lda #'/'
        bne @year
@dot:   lda dDay                ; 12.11.1986
        jsr DateNum2
        lda #'.'
        jsr DateCh
        lda dMon
        jsr DateNum2
        lda #'.'
        bne @year
@word:  lda dDay                ; 12 Nov 1986
        jsr DateNum
        lda #' '
        jsr DateCh
        lda dMon
        clc
        adc #T_MON_JAN - 1
        jsr DateWord
        lda #' '
@year:  jsr DateCh
        bit dLong
        bpl :+
        jsr Century
:       lda dYear
        jmp DateNum2
@iso:   jsr Century             ; 1986-11-12
        lda dYear
        jsr DateNum2
        lda #'-'
        jsr DateCh
        lda dMon
        jsr DateNum2
        lda #'-'
        jsr DateCh
        lda dDay
        jmp DateNum2

; Century: "19" or "20", before dYear's two digits.
Century:
        lda #19
        ldx dYear
        cpx #CENTURY
        bcs DateNum2
        lda #20
        bne DateNum2

; DateNum: A (0-99) in decimal added to dateBuf at Y, without a leading
; zero; DateNum2: in two digits. DateCh: the character A. Y on. DateNum
; and DateNum2 destroy A, X; DateCh nothing.
DateNum:
        cmp #10
        bcs DateNum2
        ora #'0'
        bne DateCh
DateNum2:
        ldx #'0'
@ten:   cmp #10
        bcc :+
        sbc #10
        inx
        bne @ten
:       pha
        txa
        jsr DateCh
        pla
        ora #'0'
DateCh: cpy #DATE_LEN - 1       ; (full: left out)
        bcs :+
        sta dateBuf,y
        iny
:       rts

; DateWord: text A (T_*, below 256) added to dateBuf at Y. Y on.
; Destroys A, X, r0, r2L, textBuf.
DateWord:
        sty dAt
        ldx #0
        jsr TextNo              ; (errors.s Text: to textBuf)
        ldy dAt
        ldx #0
@ch:    lda textBuf,x
        beq @end
        jsr DateCh
        inx
        bne @ch
@end:   rts

; TimeText: the time A (hours), X (minutes) added to dateBuf at Y, in the
; format of the user's choice (guHours): "21:42", or "9:42 pm" with 0 and
; 12 as 12. Y on. Destroys A, X, r0, r2L, textBuf.
        .assert T_CLOCK_PM = T_CLOCK_AM + 1 && T_CLOCK_PM < 256, error, "dates.s: am, pm"
TimeText:
        stx dMin
        sta dHour
        bit GU_HOURS
        bmi @h12
        jsr DateNum2
        jmp @min
@h12:   sec
        sbc #12
        bcs :+
        adc #12                 ; (am: the hour as it is)
:       bne :+
        lda #12
:       jsr DateNum
@min:   lda #':'
        jsr DateCh
        lda dMin
        jsr DateNum2
        bit GU_HOURS
        bpl @end
        lda #' '
        jsr DateCh
        lda dHour
        cmp #12
        lda #T_CLOCK_AM
        adc #0                  ; (C set from 12 on: T_CLOCK_PM)
        jmp DateWord
@end:   rts

; DateEnd: dateBuf's zero at Y. Destroys A.
DateEnd:
        lda #0
        sta dateBuf,y
        rts

        .assert T_MON_DEC = T_MON_JAN + 11 && T_MON_DEC < 256, error, "dates.s: the months in lang/texts.txt"

        .segment "BSS"

dDay:           .res 1          ; DateText: the date
dMon:           .res 1
dYear:          .res 1
dLong:          .res 1          ; bit 7: the year in four digits
dHour:          .res 1          ; TimeText
dMin:           .res 1
dAt:            .res 1          ; DateWord: Y
dateBuf:        .res DATE_LEN
