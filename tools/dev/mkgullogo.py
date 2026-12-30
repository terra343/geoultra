"""GUlliver's logo and the start page's icons as assembler data (src/gulliver/logo.inc,
starticons.inc). Own design; the logo's letters are drawn with DejaVu Serif (free fonts).

    python3 tools/dev/mkgullogo.py [preview.png]
"""
import pathlib
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = pathlib.Path(__file__).resolve().parents[2] / "src/gulliver"
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"
ICONS = {                               # 16 x 10 dots each
    "Places": """................
.......##.......
......####......
.##..######..##.
.##############.
..############..
...##########...
...####..####...
..###......###..
................""",
    "Search": """....#####.......
...##...##......
..##.....##.....
..##.....##.....
..##.....##.....
...##...##......
....########....
..........###...
...........###..
................""",
    "Commodore": """.##############.
.#............#.
.#.##.##.##.#.#.
.#............#.
.#.#.##.##.##.#.
.#............#.
.#...######...#.
.#............#.
.##############.
................""",
    "News": """.############...
.#..........###.
.#.########.#.#.
.#..........#.#.
.#.###.####.#.#.
.#.###......#.#.
.#.###.####.#.#.
.#..........#.#.
.##############.
................""",
    "Gopher": """...##......##...
..############..
..##.##..##.##..
..##.##..##.##..
..############..
...####..####...
...##.####.##...
....##.##.##....
.....######.....
................""",
    "OldWeb": """.....######.....
...##..##..##...
..#...#..#...#..
.##############.
.#...#....#...#.
.##############.
..#...#..#...#..
...##..##..##...
.....######.....
................""",
}


def logo(across):
    """The ship on its waves and the name, 168 x 30 dots, ACROSS times as wide."""
    big = Image.new("L", (168 * 8, 30 * 8), 255)
    d = ImageDraw.Draw(big)

    def shape(*points, fill=0):
        d.polygon([(x * 8, y * 8) for x, y in points], fill=fill)
    shape((3, 18), (31, 18), (27, 25), (8, 25))                 # the hull, its mast and sails
    d.rectangle((16 * 8, 2 * 8, 17.5 * 8, 18 * 8), fill=0)
    shape((15, 3), (15, 16), (4, 16))
    shape((19, 5), (19, 16), (29, 16))
    shape((17, 0), (24, 2), (17, 4))
    for x in range(0, 36, 6):                                   # waves
        d.arc((x * 8, 24.5 * 8, (x + 6) * 8, 29.5 * 8), 0, 180, fill=0, width=10)
    font = ImageFont.truetype(FONT, 25 * 8)
    d.text((42 * 8, 25 * 8), "GUlliver", font=font, fill=0, anchor="ls")
    assert d.textbbox((42 * 8, 25 * 8), "GUlliver", font=font, anchor="ls")[2] <= 168 * 8
    return big.resize((168 * across, 30), Image.BOX).point(lambda v: 0 if v < 128 else 255).convert("1")


def rows(image):
    data = bytes(255 - b for b in image.tobytes())
    wide = image.width // 8
    return [data[i:i + wide] for i in range(0, len(data), wide)]


def listed(label, lines):
    return label + ":\n" + "".join("        .byte " + ", ".join("$%02X" % b for b in line) + "\n" for line in lines)


def main():
    head = "; Made by tools/dev/mkgullogo.py: own design. %s\n"
    small, large = logo(1), logo(2)
    (HERE / "logo.inc").write_text(
        head % "30 lines, black = 1." + "        .assert LOGO_W = %d && LOGO_R = 3, error, \"web.inc: the logo's size\"\n" % (small.width // 8)
        + listed("Logo40", rows(small)) + listed("Logo80", rows(large)))
    out = head % "16 x 10 dots each, in BitmapUp's format; letters $80 on (show.s)." + "IconData:\n"
    for name, art in ICONS.items():
        lines = art.split("\n")
        assert len(lines) == 10 and all(len(x) == 16 for x in lines), name
        out += "        .byte $80 + 20          ; %s\n" % name
        for i in range(0, 10, 2):
            out += "        .byte " + ", ".join("%" + x[k:k + 8].replace("#", "1").replace(".", "0")
                                               for x in lines[i:i + 2] for k in (0, 8)) + "\n"
    out += "ICON_COUNT = %d\n" % len(ICONS)
    (HERE / "starticons.inc").write_text(out)
    if len(sys.argv) > 1:
        sheet = Image.new("1", (360, 90), 1)
        sheet.paste(small, (4, 2))
        sheet.paste(large, (4, 36))
        for n, art in enumerate(ICONS.values()):
            for y, x in ((y, x) for y in range(10) for x in range(16)):
                sheet.putpixel((4 + n * 24 + x, 74 + y), art.split("\n")[y][x] != "#")
        sheet.resize((1440, 360)).save(sys.argv[1])


if __name__ == "__main__":
    main()
