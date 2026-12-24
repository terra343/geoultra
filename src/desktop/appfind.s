; GeoUltra Desktop: the application for a document, the newest version
; (overlay 6, ovl.s; docs/design/DESKTOP.md "Opening"; the user's decisions of
; 2026-11-18: an old geoWrite document on a disk with geoWrite 1.x on it
; opened in that 1.x, not in geoWrite 2.1 on another drive, which would
; have converted it; and geoWrite 2.1 lives in a folder, /c/Writing).
; AppFind, from Document (open.s) with the document's drive and folder
; current (FE_SELECT), appClass set (the parent's class: its permanent
; name's first 12 characters) and docDrive: looks in the document's
; folder, then on each drive A-D in its root and in every folder right
; below the root (one level: the root's folders listed with FE_OPENDIR,
; at most FOLD_MAX); each application found has its version read from
; its header (the permanent name's last 4 characters, "V2.1"); the
; highest one wins, the document's folder first among equals, then the
; order searched. The search changes the drives' current folders, so
; Document makes the document's drive and folder current again
; (FE_SELECT) and then calls AppGo, which makes the winner's current (an
; application looks for its document on the document's drive in that
; drive's current folder). GEOS 2.0's deskTop takes the first one found,
; on the document's disk first; the search over folders and the choice
; between versions are GeoUltra's. Own code.

        .include "geos.inc"
        .include "desktop.inc"

        .import appName, appClass, docDrive, FileEngine, path
        .export Ov_AppFind, Ov_AppGo

        .segment "OV6"

Ov_AppFind = AppFind
Ov_AppGo = AppGo

        .include "appfind.inc"  ; (shared with gush, docrun.s)
