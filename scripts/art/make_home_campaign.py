"""Adds the campaign button to the painted home menu.

Usage: make_home_campaign.py HOME_WITH_SIX_BUTTONS.jpg OUT.jpg

The five dark buttons become six: the collection button is reused as the empty
frame of the campaign, and the others are pasted one place lower.
"""
import sys
from PIL import Image, ImageDraw, ImageFilter

src = Image.open(sys.argv[1]).convert('RGB')
out = src.copy()
X0, X1 = 252, 710
OLD = [(628, 724), (735, 818), (827, 910), (918, 1001), (1009, 1094)]
TOP, ROW, HEIGHT = 625, 82.5, 80

# The alcove behind the buttons: every line continues the colours of its edges.
for y in range(620, 1122):
    a = [sum(src.getpixel((x, y))[c] for x in range(240, 250)) / 10 for c in range(3)]
    b = [sum(src.getpixel((x, y))[c] for x in range(713, 723)) / 10 for c in range(3)]
    for x in range(250, 713):
        t = (x - 250) / 463
        out.putpixel((x, y), tuple(int(a[c] * (1 - t) + b[c] * t) for c in range(3)))


def outline(w, h):
    m = Image.new('L', (w * 4, h * 4))
    ImageDraw.Draw(m).polygon([(v[0] * 4, v[1] * 4) for v in ((3, h / 2), (27, 3), (w - 27, 3), (w - 3, h / 2), (w - 27, h - 3), (27, h - 3))], fill=255)
    return m.resize((w, h), Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.8))


def place(row, piece):
    piece = piece.resize((X1 - X0, HEIGHT), Image.LANCZOS)
    out.paste(piece, (X0, int(TOP + row * ROW)), outline(*piece.size))


pieces = [src.crop((X0, a, X1, b)) for a, b in OLD]
for i, piece in enumerate(pieces):
    place(i + 1, piece)

# Empty frame: the icon is covered with the plain wood beside it.
frame = pieces[1].copy()
w, h = frame.size
plain = frame.crop((170, 12, 290, h - 12))
frame.paste(plain, (48, 12))
frame.paste(plain.crop((0, 0, 20, h - 24)), (150, 12))

# A map with a marked road, painted four times larger and reduced.
K = 4
icon = Image.new('RGBA', (92 * K, 74 * K))
d = ImageDraw.Draw(icon)
P = lambda *v: [(x * K, y * K) for x, y in v]
sheet = P((8, 16), (32, 8), (60, 16), (84, 8), (84, 60), (60, 68), (32, 60), (8, 68))
d.polygon(P(*[(x / K + 2, y / K + 4) for x, y in sheet]), fill=(8, 4, 14, 190))
d.polygon(sheet, fill=(226, 186, 116, 255))
d.polygon(P((32, 8), (60, 16), (60, 68), (32, 60)), fill=(196, 148, 84, 255))
d.polygon(P((8, 16), (32, 8), (32, 14), (8, 22)), fill=(250, 220, 156, 255))
d.polygon(P((60, 16), (84, 8), (84, 14), (60, 22)), fill=(250, 220, 156, 255))
d.polygon(P((44, 24), (52, 38), (36, 34)), fill=(128, 86, 58, 255))
d.polygon(P((44, 24), (48, 31), (40, 29)), fill=(240, 226, 200, 255))
d.line(P((60, 60), (70, 52), (84, 54)), fill=(64, 120, 168, 255), width=4 * K)
for x, y in ((16, 56), (22, 50), (29, 47), (36, 49), (43, 52), (50, 50), (56, 44), (61, 38)):
    d.ellipse([(x - 2) * K, (y - 2) * K, (x + 2) * K, (y + 2) * K], fill=(120, 34, 30, 255))
d.line(P((69, 38), (69, 14)), fill=(70, 40, 22, 255), width=3 * K)
d.polygon(P((69, 13), (86, 19), (69, 26)), fill=(200, 38, 44, 255))
d.polygon(P((69, 13), (86, 19), (69, 18)), fill=(244, 92, 78, 255))
d.line(sheet + [sheet[0]], fill=(92, 54, 24, 255), width=2 * K, joint='curve')
icon = icon.resize((92, 74), Image.LANCZOS)
glow = Image.new('RGBA', frame.size)
glow.paste((255, 170, 70, 90), (58, 6), icon.split()[3])
frame = Image.alpha_composite(Image.alpha_composite(frame.convert('RGBA'), glow.filter(ImageFilter.GaussianBlur(6))), Image.new('RGBA', frame.size))
frame.alpha_composite(icon, (58, 4))
place(0, frame.convert('RGB'))
out.save(sys.argv[2], quality=92)
