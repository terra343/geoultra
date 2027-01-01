; GeoUltra Desktop: programs made for GeoUltra, in disk images in the home
; folder's apps/ (docs/design/PROGRAMS.md): the sidebar's and the go menu's
; "Programs" (overlay 7, which had the room). Also FavAdd, from side.s, to
; make room in the core. Own code.

        .include "geos.inc"
        .include "desktop.inc"

        .import FileEngine, path, entryInfo, entryName
        .import work, workLen, Here, Join, Setup, Slot, Find, Remove, Store, counts
        .import Pwd, appsRoot
        .import Shown, Fetch, IsSelected, IsDotDot, cur, count
        .export Ov_AppsThere, Ov_AppsPath, Ov_InApps, Ov_FavAdd
        .export appsThere

LONG_LEN        = 64            ; FE_READDIR's names

        .segment "BSS"
appsThere:      .res 1          ; 1: the sidebar has its line "Programs"

        .segment "OV7"

; Ov_AppsThere (SideLoad, at the desktop's start): appsThere = 1 when the
; home folder has apps/. Destroys A, X, Y, r0-r4, work.
Ov_AppsThere:
        lda #0
        sta appsThere
        sta path + APPS_ROOT
        sta appsRoot
        jsr AppsHome
        bcs @end
        jsr Pwd                 ; back from a program started there: as it was
        ldy workLen
        jsr Under
        bne :+
        lda path,y
        beq @root
        cmp #'/'
        bne :+
@root:  sty path + APPS_ROOT
:       lda #0
        sta r2L                 ; (no names wanted)
        sta r2H
        lda #<info
        sta r1L
        lda #>info
        sta r1H
        lda #FE_STAT
        jsr AppsCall
        bne @end
        inc appsThere
@end:   rts

; Ov_AppsPath (open.s RootOf: the line or the menu item chosen): A/X = work =
; the path of apps/, or of the disk image in it when that is all there is;
; without the folder the home folder, without that "/". Destroys Y, r0-r4.
Ov_AppsPath:
        jsr AppsHome
        bcc :+
        jmp @root
:       lda workLen             ; (no ".." there; open.s Into)
        sta appsRoot
        lda #FE_OPENDIR
        jsr AppsCall
        beq :+
        jmp @home
:
        sta handle
        lda #0
        sta files
@entry: lda #<info
        sta r1L
        lda #>info
        sta r1H
        lda #<name
        sta r2L
        lda #>name
        sta r2H
        lda #0
        sta r3L
        sta r3H
        ldy handle
        lda #FE_READDIR
        jsr FileEngine
        txa
        bne @close
        ldx files               ; (the second: two are enough to know)
        inc files
        txa
        bne @close
        ldy #$FF                ; the first one's name kept
@keep:  iny
        lda name,y
        sta first,y
        bne @keep
        lda info + FI_KIND
        sta kind
        jmp @entry
@close: ldy handle
        lda #FE_CLOSE
        jsr FileEngine
        lda files
        cmp #1
        bne @done
        lda kind
        cmp #K_UFILE
        bne @done
        ldy #$FF                ; ".dnp", any case
@len:   iny
        lda first,y
        bne @len
        ldx #EXT_LEN - 1
@ext:   dey
        bmi @done
        lda first,y
        ora #$20                ; ("." has that bit set)
        cmp DnpExt,x
        bne @done
        dex
        bpl @ext
        ldx workLen             ; "/" and its name, if it fits
        lda #'/'
        sta work,x
        ldy #0
@add:   inx
        cpx #PATH_LEN
        bcs @long
        lda first,y
        sta work,x
        beq @done
        iny
        bne @add
@home:  lda workLen             ; no apps/: the home folder itself
        ldx #0
        stx appsRoot
        sec
        sbc #APPS_LEN + 1
        sta workLen
@long:  ldx workLen             ; (too long: the folder)
        lda #0
        sta work,x
@done:  lda #<work
        ldx #>work
        rts
@root:  lda #'/'
        sta work
        lda #0
        sta work + 1
        beq @done               ; (always)

; Ov_InApps (open.s Program, a program in a disk image gone into): C clear and
; work = its whole path when the image is in the home folder's apps/ (in
; any case: the device's name is "/USB0" or "/usb0"); C set: another image, no
; application, or too long a path. Destroys A, X, Y, r0-r4.
Ov_InApps:
        lda entryInfo + FI_GTYPE
        cmp #DESK_ACC
        beq @no
        jsr AppsHome
        bcs @no
        ldy workLen
        lda path,y              ; (the part ends there)
        cmp #'/'
        bne @no
        jsr Under
        beq @is
@no:    sec
        rts
@is:    jsr Here                ; (side.s: work = path, then the name)
        bcs @no
        jmp Join

; Under: Z set when path begins as work (workLen letters, in any case). Keeps
; Y. Destroys A, X.
Under:  ldx workLen
@cmp:   dex
        bmi @yes
        lda work,x
        jsr Upper
        sta kind
        lda path,x
        jsr Upper
        cmp kind
        beq @cmp
        rts
@yes:   lda #0
        rts

Upper:  cmp #'a'
        bcc :+
        cmp #'z' + 1
        bcs :+
        and #$DF
:       rts

; AppsHome: work = the home folder (FE_HOME) and "apps", workLen its length. C
; set without a home folder.
AppsHome:
        lda #<work
        sta r1L
        lda #>work
        sta r1H
        lda #FE_HOME
        jsr FileEngine
        txa
        bne @none
        ldy #$FF
@len:   iny
        lda work,y
        bne @len
        cpy #2
        bcc @none
        ldx #0
@add:   lda AppsDir,x
        sta work,y
        beq @end
        inx
        iny
        bne @add
@end:   sty workLen
        clc
        rts
@none:  sec
        rts

; AppsCall: function A of the file engine with r0 = work. A its A, X its
; error, Z set without one.
AppsCall:
        ldx #<work
        stx r0L
        ldx #>work
        stx r0H
        jsr FileEngine
        cpx #0
        rts

AppsDir:        .byte "apps", 0
APPS_LEN        = * - AppsDir - 1
DnpExt:         .byte ".dnp"
EXT_LEN         = * - DnpExt

handle:         .res 1
files:          .res 1
kind:           .res 1          ; the first entry's; InApps: a letter
info:           .res INFO_LEN
name:           .res LONG_LEN + 4
first:          .res LONG_LEN + 4

; FavAdd (file > add favourite, C=F): the cursor's entry when it is a
; selected folder, else the current folder, at the end of the
; favourites (the first dropped when full; one already there not added
; again); the sidebar drawn again, then saved (the user saw no reaction
; while saving first, 2026-11-06).
Ov_FavAdd:
        jsr Here                ; the current folder
        bcs @end
        lda count
        ora count+1
        beq @add
        lda cur
        ldx cur+1
        jsr IsSelected
        beq @add
        lda cur
        ldx cur+1
        jsr Fetch
        jsr IsDotDot            ; (".." selected: the current folder)
        beq @add
        lda entryInfo + FI_KIND
        cmp #K_FOLDER
        beq :+
        cmp #K_UDIR
        bne @add
:       jsr Join                ; the selected folder
        bcs @end
@add:   ldx #L_FAV
        jsr Setup
        jsr Find
        bcc @end                ; (there already)
        lda counts + L_FAV
        cmp #LIST_MAX
        bcc :+
        lda #0                  ; full: the first dropped
        jsr Remove
:       lda counts + L_FAV
        jsr Slot
        jsr Store
        inc counts + L_FAV
        jmp Shown               ; (side.s: drawn, then saved; the headings'
                                ; overlay 3 takes this one's place)
@end:   rts

