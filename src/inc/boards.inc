; The standard address book's boards, for books.inc (GUlliver, GUru).
; Standard: a group with "|" before it, then its boards: "HOST:PORT/TYPE NAME" (boards.s AddressRead).
; Those that GUru was tried with on 2026-12-31 (docs/design/GURU.md "Real boards"): public boards,
; run by hobbyists.
Standard:
        .byte "|PETSCII boards", 0
        .byte "bbs.retrocampus.com:6510 Retrocampus", 0
        .byte "wordbbs.hopto.org:64128 Word BBS", 0
        .byte "the-hidden.hopto.org:64128 The Hidden", 0
        .byte "bbs.retrohack.se:64128 Retrohack", 0
        .byte "thecabinbbs.com:6400 The Cabin", 0
        .byte "cottonwoodbbs.dyndns.org:6502 Cottonwood", 0
        .byte "borderlinebbs.dyndns.org:6400 Borderline", 0
        .byte "particlesbbs.dyndns.org:6400 Particles!", 0
        .byte "antidote.hopto.org:64128 Antidote", 0
        .byte "|C128 PETSCII 80", 0     ; (80 columns; Synchronet's port for that is 128)
        .byte "bbs.idreamtin8bits.com:8502/80 iDreamtIn8Bits BBS", 0 ; (ours; its 40 columns: boards.s Own)
        .byte "elevenses.bbs.io:128/80 Elevenses", 0
        .byte "vert.synchro.net:128/80 Vertrauen", 0
        .byte "bbs.digitalrainbow.info:128/80 Digital Rainbow", 0
        .byte "bbs.commodorearchivebbs.com:128/80 Commodore Archive", 0
        .byte "funtopia.synchro.net:128/80 Funtopia", 0
        .byte "jerseyjam.com:128/80 Jersey Jam", 0
        .byte "tacopronto.bbs.io:2128/80 Taco Pronto", 0
        .byte "magnumbbs.net:128/80 Magnum", 0
        .byte "bbs.4d2.org:128/80 4d2 dot org", 0
        .byte "c3bbs.retronetworking.org:128/80 C3BBS", 0
        .byte "|ANSI boards", 0
        .byte "blackflag.acid.org:31337 ACiD Underworld", 0
        .byte "bbs.bottomlessabyss.net:2023 The Bottomless Abyss", 0
        .byte "fluph.zapto.org Fluph", 0
        .byte "xibalba.l33t.codes:44510 Xibalba", 0
        .byte "d1st.org Distortion", 0
        .byte "bbs.pharcyde.org The Pharcyde", 0
        .byte "blackice.bbsindex.de Black ICE", 0
        .byte "agency.bbs.nz Agency", 0
        .byte "20forbeers.com:1337 20 for Beers", 0
        .byte "absinthebbs.net:1940/ansi aBSiNTHE", 0
        .byte 0
