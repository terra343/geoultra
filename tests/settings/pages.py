"""GeoUltra Settings' pages for the tests (settings.s, the user's layout of
2026-12-10): the side list holds groups, each page is a tab in the title
bar. goto() opens a page as a user does: a click on its group, then (not
its group's first page) on its tab, the tab's left edge read from
Settings' tabX/tabXH. The groups as settings.s Groups."""
SIDE_TOP, SIDE_ROW = 16, 16                 # (settings.inc)
TAB_Y = 8                                   # (the title bar: y 1-14)
# PAGE_* (settings.inc): 0 Theme, 1 Desktop, 2 System, 3 Time, 4 Drives,
# 5 REU, 6 Pointer, 7 Start, 8 Printing, 9 Serials, 10 Compatibility,
# 11 Language, 12 Tasks, 13 File boxes
TABS = [[0, 1, 6], [2, 7, 3, 11], [4, 5, 12], [8], [10, 9, 13]]   # per group, its pages


def group_of(page):
    return next(g for g, pages in enumerate(TABS) if page in pages)


def goto(press, read, s, page, **kw):
    """PRESS(x, y, **kw) clicks; READ(addr) gives a byte; S: Settings'
    labels. The page opened (its group, then its tab)."""
    g = group_of(page)
    press(20, SIDE_TOP + g * SIDE_ROW + 7, **kw)
    i = TABS[g].index(page)
    if len(TABS[g]) > 1:                    # (also the first: the group may
                                            # have been open on another tab)
        x = read(s["tabX"] + i) | read(s["tabXH"] + i) << 8
        press(x + 4, TAB_Y, **kw)
