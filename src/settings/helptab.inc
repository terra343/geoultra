; The help panel's tables (help.s).
; Per page (PAGE_*): its text's first number and parts (0: no panel).
PageHelp:
        Help 0, 0                       ; Theme
        Help T_HLP_P_DESKTOP, 2
        Help T_HLP_P_SYSTEM, 3
        Help T_HLP_P_TIME, 3
        Help T_HLP_P_DRIVES, 2
        Help 0, 0                       ; REU
        Help T_HLP_P_POINTER, 2
        Help T_HLP_P_START, 2
        Help T_HLP_P_PRINT, 2
        Help T_HLP_P_SERIALS, 2
        Help T_HLP_P_COMPAT, 2
        Help T_HLP_P_LANG, 2
        Help T_HLP_P_TASKS, 2
        Help T_HLP_P_BOXES, 2
        .assert * - PageHelp = 3 * PAGES_N, error, "a help per page"
; Per setting: its row's label (choice.s ROW_LABEL), then the same.
RowHelp:
        .word TX_BASE + T_DSK_VIEW
        Help T_HLP_VIEW, 2
        .word TX_BASE + T_DSK_TOOLBAR
        Help T_HLP_TOOLBAR, 2
        .word TX_BASE + T_DSK_CLOCK
        Help T_HLP_CLOCK, 2
        .word TX_BASE + T_DSK_PANES
        Help T_HLP_PANES, 2
        .word TX_BASE + T_DSK_SORT
        Help T_HLP_SORT, 2
        .word TX_BASE + T_DSK_EXISTING
        Help T_HLP_EXISTING, 2
        .word TX_BASE + T_DSK_DELETE
        Help T_HLP_DELETE, 1
        .word TX_BASE + T_DSK_COLOURS
        Help T_HLP_COLOURS, 2
        .word TX_BASE + T_SPG_TURBO
        Help T_HLP_TURBO, 2
        .word TX_BASE + T_SPG_HIBERNATE
        Help T_HLP_HIBERNATE, 2
        .word TX_BASE + T_TIM_SUMMER
        Help T_HLP_SUMMER, 2
        .word TX_BASE + T_STA_HOME
        Help T_HLP_HOME, 2
        .word TX_BASE + T_STA_SCREEN
        Help T_HLP_SCREEN, 2
        .word TX_BASE + T_PRN_PRINTER
        Help T_HLP_PRINTER, 2
        .word TX_BASE + T_PRN_TIMING
        Help T_HLP_TIMING, 3
        .word TX_BASE + T_PRN_FONTS
        Help T_HLP_FONTS, 2
        .word TX_BASE + T_PRN_PAPER
        Help T_HLP_PAPER, 2
        .word TX_BASE + T_PRN_LOOK
        Help T_HLP_LOOK, 2
        .word TX_BASE + T_SER_LABEL
        Help T_HLP_SERIAL, 2
        .word TX_BASE + T_CMP_Y2K
        Help T_HLP_Y2K, 2
        .word TX_BASE + T_CMP_BACKUP
        Help T_HLP_BACKUP, 2
        .word TX_BASE + T_CMP_BYPASS
        Help T_HLP_BYPASS, 2
        .word LLang
        Help T_HLP_LANGUAGE, 2
        .word TX_BASE + T_LANG_PROGRAMS
        Help T_HLP_PROGRAMS, 2
        .word TX_BASE + T_LANG_DATES
        Help T_HLP_DATES, 1
        .word TX_BASE + T_LANG_NUMBERS
        Help T_HLP_NUMBERS, 1
        .word TX_BASE + T_LANG_TIME
        Help T_HLP_TIME, 1
        .word TX_BASE + T_BOX_SIZE
        Help T_HLP_SIZE, 2
        .word TX_BASE + T_BOX_ORDER
        Help T_HLP_ORDER, 1
ROWS_N          = (* - RowHelp) / 5
