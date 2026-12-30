; "GU PDF A4 data", "GU PDF Ltr data" (pdfa4, pdfletter): the PDF text GU PDF A4 and GU PDF Letter write
; (src/printer/pdf.s), as scripts (pdfscript.inc); data files on drive E
; that the driver reads into its work area for StartPrint and StopPrint
; (the driver's 1600 bytes did not hold them). Assembled at 0: a table
; of words (W_*, pdfscript.inc), the offsets of the scripts SFirst (which
; runs on into SImage), SImage, SStop and SStop2 and of the texts the
; driver's codes write, then those scripts and texts. A page is five objects (since
; 2026-12-02, colour): the image mask, the paper image (80 x 94 cards'
; background colours over the Ultimate 64's palette), the ink image (their
; ink colours, the mask as its /Mask: PDF 1.3 explicit masking), the
; content (paper, then ink) and the page; after SStop and SStop2 the
; kernal appends the two images' 7520 bytes each (FE_PDFCOL).
; The image 8" x 9.4" = 576 x 676.8 points,
; centred: on A4 (595 x 842 points) at 9.5, 82.6; on Letter (LETTER
; defined: 612 x 792) at 18, 57.6. Own code, 2026-11-16.

        .include "pdfscript.inc"
; The file's second part, as large as the driver reads at once (pdfdata.cfg), has
; the text pages (2026-12-29): the same table, other scripts. Their objects: the text
; (the kernal's, PDF_TEXT, a content stream), its length (PDF_LEN), a stream before it with
; the font and the place of the first line (66 lines: 12 points apart on A4, 11.6 on
; Letter), the font (Courier 12: 80 letters are 8") and the page.

.ifdef LETTER
.define CONTENT "q 576 0 0 676.8 18 57.6 cm /P Do /I Do Q"
.define MEDIA "/MediaBox [0 0 612 792]"
.define PLACE "BT /F 12 Tf 11.6 TL 18 779 Td"
.else
.define CONTENT "q 576 0 0 676.8 9.5 82.6 cm /P Do /I Do Q"
.define MEDIA "/MediaBox [0 0 595 842]"
.define PLACE "BT /F 12 Tf 12 TL 9.5 807 Td"
.endif
.define COLOURS " /Width 80 /Height 94 /BitsPerComponent 8 /ColorSpace [/Indexed /DeviceRGB 15 <000000FFFFFF88393267B6BD8B3F9655A04940318DBFCE728B5429574200B8696250505078787894E0897869C49F9F9F>]"

; What both parts have: the table and the first page's start; the end of a page and the texts.
.macro HEAD
        .word SFirst, SImage, SStop, SStop2, SStop3, TObj, TRef, TInUse
        .word SXref1, SXrefN, SNone, SPrev, TFolder, TStamp, TExt
        .assert * = 2 * W_N, error, "pdfdata.s: the table and W_N differ"
SFirst: .byte "%PDF-1.4", 10, "%", $E2, $E3, $CF, $D3, 10
        .byte C_AT, V_CAT, "1 0 obj", 10, "<< /Type /Catalog /Pages 2 0 R >>", 10, "endobj", 10
.endmacro
.macro REST
        .byte C_PAGE, 0
        .byte C_AT, V_TREE, "2 0 obj", 10, "<< /Type /Pages /Count ", C_NUM, V_PAGES
        .byte " /Kids [ ", C_KIDS, 0, "] >>", 10, "endobj", 10
        .byte C_AT, V_XREF, "xref", 10, C_SUB, W_XREF1
        .byte C_ENTRY, V_IMG, C_ENTRY, V_PAP, C_ENTRY, V_COL, C_ENTRY, V_CONT, C_ENTRY, V_PAGE
        .byte "trailer", 10, "<< /Size ", C_ONUM, 5, " /Root 1 0 R", C_SUB, W_NONE
        .byte " >>", 10, "startxref", 10, C_NUM, V_XREF, 10, "%%EOF", 10, 0
; The texts the driver's codes write (moved here from pdf.s 2026-12-02,
; for the colour's room in the driver).
SXref1: .byte "0 8", 10, "0000000000 65535 f ", 10, C_ENTRY, V_CAT, C_ENTRY, V_TREE, 0
SXrefN: .byte "2 1", 10, C_ENTRY, V_TREE, C_ONUM, 0, " 5", 10, 0
SPrev:  .byte " /Prev ", C_NUM, V_PREV
SNone:  .byte 0
TObj:   .byte " 0 obj", 10, 0
TRef:   .byte " 0 R ", 0
TInUse: .byte " 00000 n ", 10, 0
TFolder:.byte "print", 0
TStamp: .byte "-20", 0
TExt:   .byte ".pdf", 0
.endmacro

        .segment "CODE"
        .scope Dots
        HEAD
SImage: .byte C_AT, V_IMG, C_OBJ, 0
        .byte "<< /Subtype /Image /Width 640 /Height 752 /ImageMask true"
        .byte " /Decode [1 0] /Length 60160 >>", 10, "stream", 10, 0
SStop:  .byte 10, "endstream", 10, "endobj", 10
        .byte C_AT, V_PAP, C_OBJ, 1, "<< /Subtype /Image", COLOURS
        .byte " /Length 7520 >>", 10, "stream", 10, 0
SStop2: .byte 10, "endstream", 10, "endobj", 10
        .byte C_AT, V_COL, C_OBJ, 2, "<< /Subtype /Image", COLOURS
        .byte " /Mask ", C_REF, 0, "/Length 7520 >>", 10, "stream", 10, 0
SStop3: .byte 10, "endstream", 10, "endobj", 10
        .byte C_AT, V_CONT, C_OBJ, 3, "<< /Length ", .sprintf("%d", .strlen(CONTENT))
        .byte " >>", 10, "stream", 10, CONTENT, 10, "endstream", 10, "endobj", 10
        .byte C_AT, V_PAGE, C_OBJ, 4, "<< /Type /Page /Parent 2 0 R ", MEDIA
        .byte " /Resources << /XObject << /P ", C_REF, 1, "/I ", C_REF, 2, ">> >> /Contents ", C_REF, 3
        .byte ">>", 10, "endobj", 10
        REST
        .endscope

        .segment "TEXT"
        .scope Text
        HEAD
SImage: .byte C_AT, V_IMG, C_OBJ, 0, "<< /Length ", C_REF, 1, ">>", 10, "stream", 10
SStop:  .byte 0                 ; (the text follows)
SStop2: .byte 10, "endstream", 10, "endobj", 10, C_AT, V_PAP, C_OBJ, 1, 0       ; (its length)
SStop3: .byte 10, "endobj", 10
        .byte C_AT, V_COL, C_OBJ, 2, "<< /Length ", .sprintf("%d", .strlen(PLACE))
        .byte " >>", 10, "stream", 10, PLACE, 10, "endstream", 10, "endobj", 10
        .byte C_AT, V_CONT, C_OBJ, 3, "<< /Type /Font /Subtype /Type1 /BaseFont /Courier"
        .byte " /Encoding /WinAnsiEncoding >>", 10, "endobj", 10
        .byte C_AT, V_PAGE, C_OBJ, 4, "<< /Type /Page /Parent 2 0 R ", MEDIA
        .byte " /Resources << /Font << /F ", C_REF, 3, ">> >> /Contents [ ", C_REF, 2, C_REF, 0
        .byte "] >>", 10, "endobj", 10
        REST
        .endscope
