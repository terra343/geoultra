"""Where GeoUltra128's kernal differs from GEOS 128 2.0 on purpose, or in
something no program can rely on: harness128.py --geoultra reports these
cases as "known" and not as FAIL. (A pattern of the case's name, the compared
items that may differ ("hang": it need not return), or None for all, and why.) A real gap does not belong
here."""

CASES = []                      # (make conformance128 takes every file here)

KNOWN = [
    # --- our own design or data ---
    (r"SetMsePic a block, drawn by MainLoop$", ["box"],
     "the same block; what lies under it on the screen is not, so fewer pixels change in GEOS"),
    (r"Rectangle after SetNewMode 40 to 80$", ["changed:vdc", "changed:front"],
     "the same rectangle; GEOS 128 also changes the screen's left edge (its pointer) and its own variables"),
    (r"SetPattern \d+$", ["zp:$22-$23"], "the patterns lie at another address"),
    (r"FirstInit$", None, "addresses of our own font, patterns and routines"),
    (r"64 dialog: (dialog drawn|custom position|press outside|DBUSRICON|DBGRPHSTR)", ["screen", "bg", "fore"],
     "the buttons' lettering is our own"),
    (r"64 dialog: DBVARSTR from r5$", None,
     "a box without a shadow: GEOS 128 does not double its icons' places, only their widths"),
    (r"64 menu: press outside the menu$", None, "what a press outside does is the deskTop's (otherPressVec)"),
    (r"PutChar A past x 319$", None, "rightMargin as our desktop leaves it (319)"),
    (r"(dialog with the six system icons|custom box with DOUBLE_W, (drawn|press at x (60|100|204|388|776)))$",
     ["screen", "bg"], "the buttons' lettering is our own"),
    (r"64 dialog: DBGETFILES", None, "the taller file box, with drive letters and sorting (#62); its frame is compared in ui128.py"),
    (r"(the arrow, drawn by MainLoop|SetMsePic ARROW after a block)$", ["box"], "our own arrow"),
    (r"(GetRandom from )", None, "another random generator"),
    (r"(BRK through BRKVector)", None, "what lies below the program on the stack"),
    (r"64 load: StartAppl warm state$", None, "the stack pointer, 3 higher"),
    (r"(AccessCache save block 3|MoveBData count 0|ColorCard set|ColorRectangle in|SetMsePic in 40|Rectangle to the background"
     r"|SetColorMode \d in 40)", ["changed:front", "changed:back"], "our kernal's own variables"),
    # --- the values of registers and flags nobody documents ---
    (r"(ExitTurbo|GetNextChar with no key)$", ["X"], "X, not documented"),
    (r"Processes: registers after RestartProcess$", ["A"], "A, not documented"),
    (r"64 misc: (Cmp|DShift|Ddec)", ["A", "front:$4380-$4380"], "the overflow flag, not documented"),
    (r"(SetColorMode \d|SetNewMode)", ["vdcregs", "zp:$27-$27", "io:$d030-$d030", "changed:vdc", "vdc:$4000-$47cf"],
     "the VDC's timing and unused address registers; 1 MHz; the attributes cleared"),
    (r"(MouseOff|MouseUp after MouseOff|PromptOn then PromptOff|InitTextPrompt 9, PromptOn)$",
     ["zp:$30-$30", "io:$d002-$d003", "box"], "icons off in the test's start; the prompt's place while off, its height"),
    (r"64 getstring: GetString prompt sprite$", None, "the prompt is a line higher, as GEOS 2.0's"),
    (r"Sprite: ", ["io:$d010-$d010"], "bit 0: the pointer's own place"),
    (r"(HideOnlyMouse|TempHideMouse) with the pointer shown$", ["box"], "the pointer's place in the test"),
    # --- GEOS 128 draws or counts outside the screen; GeoUltra does not ---
    (r"64 graphics: GetScanLine y=20\d", None, "lines below the screen: the last one"),
    (r"64 graphics: .*(wild x2|ADD1_W x)", None, "x outside the screen"),
    (r"64 text: (SmallPutChar 'g' top above line 0|PutString UPLINE and HOME)", None, "text above line 0"),
    (r"menu right DOUBLE_W 140, press at x (200|250|500)$", None,
     "GEOS 128 does not take DOUBLE_W off a menu's side: presses beside it count"),
    # --- GeoUltra allows more ---
    (r"GetFile desk accessory larger than 24K$", ["hang", "front:$4e80-$4e81"],
     "allowed (they swap to the REU), so the test's file, which is no program, is started"),
    (r"GetFile application with ST_LD_AT_ADDR$", ["front:$4e87-$4e87", "front:$4e80-$4e82"],
     "returns after loading, as HG2G says; GEOS 128 goes to the deskTop"),
    (r"ChangeDiskDevice 9$", None, "drives are images"),
]
