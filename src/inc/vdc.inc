; The 80-column drawing of GeoUltra128 (src/vdc/): its interface and what
; its files share. docs/design/C128.md: "The memory map" (1, 9, 10), "The
; switch to block 0". Sources: HG2G's routine descriptions, what GEOS 128
; 2.0 was seen to do (tests/vdc/record.py), the VDC's registers as in
; Mapping the Commodore 128.
;
; WHERE IT RUNS. In RAM block 0 from $E000 (or $C100) up, seen through
; common RAM at the top (mmuRam: 8 KB for $E000, 16 KB for $C100), with
; mmuConfig = RAM_IO: I/O and the program's memory of block 1 below $C000
; (below $E000 with 8 KB). It changes its own code, so it cannot be ROM. It
; calls nothing of block 1's kernal and reads none of its data.
;
; HOW IT IS CALLED. Through a stub that turns common RAM on and off
; (tests/vdc/vdctest.s, FarCall). All registers go in and out; the flags too:
; N and C are inputs (VdcDrawPoint, VdcDrawLine), C is an output
; (VdcTestPoint). Inputs are GEOS's: A, X, Y, r0-r15, and from zero page
; dispBufferOn and graphMode; the routine names are GEOS's with Vdc before
; them, and so are what they return and destroy. Beyond that:
;   vdcParPattern   8 bytes below $C000 in block 1 (its address is the
;                   linker's, a symbol of the .cfg): the current pattern. The
;                   caller copies (curPattern) there before VdcRectangle: the
;                   system's patterns lie where block 0 is visible.
;   vdcClrMode      $88BE, GEOS's: written by VdcSetColorMode and VdcInit.
;   VdcAppCall13/14 called by VdcBitOtherClip for the program's routines (r13),
;                   (r14): segment VDCBOTH, the same bytes at the same address
;                   in both blocks (both.s).
;
; ENTRIES, with inputs and outputs at each routine:
;   vdc.s      VdcInit (once, A = 0: 60 Hz, else 50), VdcShow, VdcSetColorMode,
;              VdcColorCard, VdcColorRectangle; for other code that uses the
;              VDC: VdcEnter, VdcLeave, VdcSeek, VdcReadAt, VdcWriteAt,
;              VdcPutReg, VdcGetReg, VdcFillPages
;   draw.s     VdcNormalizeX, VdcGetScanLine, VdcHorizontalLine, VdcInvertLine,
;              VdcRecoverLine, VdcVerticalLine, VdcRectangle,
;              VdcFrameRectangle, VdcInvertRectangle, VdcRecoverRectangle,
;              VdcImprintRectangle, VdcDrawPoint, VdcTestPoint, VdcDrawLine;
;              VdcBitRows (not GEOS's: the lines of a glyph, for text)
;   bitmap.s   VdcBitmapUp, VdcBitmapClip, VdcBitOtherClip
;   sprites.s  VdcSprites (from MainLoop, or an interrupt), VdcTempHideMouse,
;              VdcHideOnlyMouse, VdcSetMsePic, VdcDrawSprite, VdcPosSprite;
;              VdcPointer (not GEOS's: the busy pointer, VP_... in hw128.inc).
;              Enabling, doubling: the VIC-II's registers, as on the C64.
; Block 0's $133B-$1CEC are sprites.s's buffers.
;
; INTERRUPTS may come at any time. The VDC has one register pointer, one
; memory address and one copy source for all: an interrupt that touches the
; VDC in the middle of a sequence spoils it. So
;   vdcBusy         is not 0 while a routine of this code uses the VDC (it
;                   counts nested calls). Code called from an interrupt must
;                   leave the VDC alone then, and try again at the next one:
;                   VdcSprites does so by itself. vdcBusy lies in block 0.
; All other code that uses the VDC does it with interrupts off or between
; vdcBusy + 1 and - 1 (VdcEnter, VdcLeave).

        .include "hw.inc"
        .assert MACHINE = 128, error, "vdc.inc: the C128 only"

; GEOS 128's variables: two registers as they are to be while the 80-column
; picture is shown. Programs take them for their own fills and copies
; (GeoLudo: scr80polar with bit 7 to register 24, then the count).
scr80polar      = $88BC         ; VDCR_CONTROL: reverse
scr80colors     = $88BD         ; VDCR_COLORS
vdcClrMode      = $88BE
VDC_POLAR       = $40           ; as the kernal starts with them (init.s)
MONO_COLORS     = $E0           ; the ground light grey, the pixels black

; Colour modes (VdcSetColorMode)
VDC_MONO        = 0             ; 640 x 200
VDC_CLR1        = 1             ; 640 x 176, 8 x 8 cells, 16 KB VDC RAM
VDC_CLR2        = 2             ; 640 x 200, 8 x 8 cells, 64 KB, as 3 and 4
VDC_CLR3        = 3             ; 8 x 4
VDC_CLR4        = 4             ; 8 x 2
VDC_MODES       = 5

; The screens
VDC_WIDTH       = 640
VDC_HEIGHT      = 200
VDC_LINE        = 80            ; bytes
BACK_UPPER      = $6000         ; background screen, lines 0-99
BACK_LOWER      = $A040         ; and 100-199
BACK_SPLIT      = 100           ; first line of the lower part
ATTR_CLR1       = $3880         ; attributes: mode 1, modes 2-4
ATTR_CLR2       = $4000

; VDC registers beside hw128.inc's
VDCR_ROWS       = 6             ; rows shown
VDCR_CELL_LINES = 9             ; lines in a row - 1
VDCR_ATTR_HI    = 20
VDCR_ATTR_LO    = 21
VDCR_CONTROL    = 24            ; bit 7 copy (0: fill), bit 6 reverse
VDCR_COLORS     = 26
VDCR_CHARSET    = 28            ; bit 4: 64 KB addressing
CHARSET_16K     = $2F           ; its values
CHARSET_64K     = $3F
VDCR_COUNT      = 30            ; starts a fill or a copy
VDCR_REFRESH    = 36
VDC_READY       = $80           ; vdcAddr read

; dispBufferOn is tested with bit: N = foreground, V = background
        .assert ST_WR_FORE = $80 && ST_WR_BACK = $40, error, "vdc.inc: dispBufferOn"

; VdcWait: until the selected register can be used. Destroys N, V, Z.
.macro  VdcWait
        .local @wait
@wait:  bit vdcAddr
        bpl @wait
.endmacro
