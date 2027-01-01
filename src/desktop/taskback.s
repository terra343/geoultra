; GeoUltra Desktop: back from another task (overlay 7, which had the
; room). A drive mounted or unmounted there stayed as it was on this
; desktop's screen: the kernal has the drives right again (module 169,
; Resync), but nothing drew them (the user's hand test of Beta 5,
; 2026-12-23). Own code.

        .include "geos.inc"
        .include "desktop.inc"

        .import Status, SideRedraw, Reread, CdPath, path
        .export Ov_TaskBack

        .segment "OV7"

; Ov_TaskBack (ClockTick, guTaskBack set: a switch came back to this
; task, or its popup was asked for here): the status line drawn again
; (the tasks' count). When the drives are not those of the last time (the
; sum over their types, banks and tracks), the sidebar and the list too,
; read anew: a task whose current drive is gone is on another one by
; now, and its desktop at "/" when it was in a folder there. The first time counts as a change. Reread last: it may fetch
; another overlay. Destroys A, X, Y, r0-r15.
Ov_TaskBack:
        jsr Status
        lda guDrvFlags          ; the drives' track counts lie before
        sec                     ; their flags (reudrv.s, drvTracks)
        sbc #4
        sta r0L
        lda guDrvFlags+1
        sbc #0
        sta r0H
        lda #0
        ldy #3
@drive: asl a                   ; (the carry comes back in: no bit lost)
        adc driveType,y
        asl a
        adc ramBase,y
        asl a
        adc (r0),y
        dey
        bpl @drive
        cmp drivesSum
        beq @end
        sta drivesSum
        jmp Anew
@end:   rts

        .segment "CODE"         ; (the sidebar's headings are in overlay 3)

Anew:   jsr SideRedraw
        jsr CdPath              ; (this task's folder, taskcwd.s: gone with
        txa                     ; its drive?)
        beq @read
        lda #0                  ; then to the top, "/"
        sta path + 1
        sta path + APPS_ROOT
        jsr CdPath
@read:  jmp Reread

        .segment "BSS"

drivesSum:      .res 1          ; (any value at the start: one redraw more)
