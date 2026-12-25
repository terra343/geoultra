"""GeoUltra's four mouse pointers, own drawings as text: the kernal's build
(tools/dev/mkpointers.py) and the Companion's pointer editor use them.

DESIGNS: 24 x 21, "#" a pixel, "h" or "H" the hot spot (the pixel that
points), without or with a pixel there. DESIGNS80: the C128's 80 columns,
16 x 8 dots half as wide: "#" black, "o" white, "." what is behind; the
hot spot before the picture.
"""

DESIGNS = [
    ("classic arrow", """
H#
###
####
#####
######
#######
#####
##.##
#...##
....##
.....##
.....##
"""),
    ("large arrow", """
H
##
###
####
#####
######
#######
########
#########
##########
###########
############
#######
###.###
##..###
#....###
.....###
......###
......###
"""),
    ("hand", """
....H
...###
...###
...###
...###
...######
...#########
.#.##########
#############
#############
#############
.############
..##########
..##########
...########
...########
"""),
    ("crosshair", """
.......#
.......#
.......#
.......#
.......#
.......#
.......
######.h.######
.......
.......#
.......#
.......#
.......#
.......#
.......#
"""),
]

DESIGNS80 = [
    ("classic arrow", (0, 0), """
##ooo...........
####ooo.........
######ooo.......
########ooo.....
##########o.....
########ooo.....
##oo####ooo.....
ooooo.####o.....
"""),
    ("large arrow", (0, 0), """
###oo...........
######oo........
#########oo.....
############oo..
###############o
#########ooooooo
###oo#####oo....
ooo..oo#####oo..
"""),
    ("hand", (5, 0), """
...o###o........
...o###o........
...o#######ooo..
oo.o##########oo
###o############
o##############o
.o############o.
..o##########o..
"""),
    ("crosshair", (7, 3), """
......o##o......
......o##o......
ooooooo..ooooooo
######....######
ooooooo..ooooooo
......o##o......
......o##o......
................
"""),
]
