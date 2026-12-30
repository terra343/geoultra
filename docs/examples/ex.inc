; ex.inc: the names the examples use. GEOS 2.0's from HG2G
; (docs/reference/GEOS_REFERENCE.md, GEOS_API_REFERENCE.md), GeoUltra's from
; docs/reference/TECHNICAL_REFERENCE.md. (guinfo.s has its own, to be one file.)

; Zero page: GEOS's registers
r0L             = $02
r0H             = $03
r1L             = $04
r1H             = $05
r2L             = $06
r2H             = $07
r3L             = $08
r3H             = $09
r4L             = $0A
r4H             = $0B
r7L             = $10
r7H             = $11
r9L             = $14
r9H             = $15
r10L            = $16
r11L            = $18
r11H            = $19
rightMargin     = $37           ; word: 319, or 639 in a C128's 80 columns
graphMode       = $3F           ; C128: bit 7 set in 80 columns

; Variables
c128Flag        = $C013         ; bit 7 set on a C128
appMain         = $849B         ; word: called at every turn of MainLoop
otherPressVec   = $84A9         ; word: a click outside menus and icons
mouseData       = $8505         ; bit 7 clear: the button is down
hours           = $8519
minutes         = $851A
seconds         = $851B

; Jump table
InitProcesses   = $C103
RestartProcess  = $C106
Rectangle       = $C124
FrameRectangle  = $C127
SetPattern      = $C139
PutChar         = $C145
PutString       = $C148
StartMouseMode  = $C14E
DoMenu          = $C151
DoIcons         = $C15A
PutDecimal      = $C184
GotoFirstMenu   = $C1BD
SaveFile        = $C1ED
FindFile        = $C20B
EnterDeskTop    = $C22C
RstrAppl        = $C23E
DoDlgBox        = $C256
OpenRecordFile  = $C274
CloseRecordFile = $C277
PointRecord     = $C280
AppendRecord    = $C289
ReadRecord      = $C28C
WriteRecord     = $C28F
SetColorMode    = $C2F5         ; C128 only
ColorRectangle  = $C2FB         ; C128 only

; Constants
DOUBLE_W        = $8000         ; C128: an x coordinate doubled in 80 columns
ADD1_W          = $2000         ; ... and one more, for a right edge
DOUBLE_B        = $80           ; ... the same for cards (bytes)
HORIZONTAL      = $00
VERTICAL        = $80
MENU_ACTION     = $00
SUB_MENU        = $80
OK              = 1
DBTXTSTR        = 11
DEF_DB_POS      = $80
FILE_NOT_FOUND  = 5

; GeoUltra
guSignature     = $C0E0         ; "GU"
guExtTable      = $C0E4         ; word: the extension jump table's address
EXT_FILEENGINE  = 30            ; the file engine, A = function
EXT_POINTER     = 35            ; C128: the pointer drawn in a loop of your own
FE_CLOSE        = 4
FE_OPEN         = 13
FE_READ         = 14
FE_HOME         = 26
FO_READ         = 0

; LoadW address, value: a word stored.
        .macro LoadW dest, value
        lda #<(value)
        sta dest
        lda #>(value)
        sta dest+1
        .endmacro
