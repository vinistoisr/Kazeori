"""Make Kazeori.pdf: the magic launch document for the reMarkable 2.

The row of 12 squares matches launcher/watcher.c (MARK, MARK_X0, MARK_STEP, MARK_Y).
Usage: python make_doc.py OUT.pdf
"""
import sys
from reportlab.pdfgen import canvas

PX = 72 / 226
W, H = 1404 * PX, 1872 * PX
MARK, X0, STEP, Y = "110101001011", 414, 48, 1240

c = canvas.Canvas(sys.argv[1], pagesize=(W, H))
c.setTitle("Kazeori")
c.setAuthor("Kazeori")

# Minimalist framed washi border
c.setStrokeColorRGB(0.1, 0.1, 0.1)
c.setLineWidth(1.5 * PX)
c.rect(56 * PX, 56 * PX, W - 112 * PX, H - 112 * PX, stroke=1, fill=0)

# Draw a crisp origami paper airplane emblem centered above the title
cx, cy = W / 2, H - 520 * PX
s = 1.6 * PX
p = c.beginPath()
p.moveTo(cx + 75 * s, cy + 12 * s)
p.lineTo(cx - 65 * s, cy + 44 * s)
p.lineTo(cx - 32 * s, cy + 2 * s)
p.lineTo(cx - 58 * s, cy - 36 * s)
p.close()
c.setFillColorRGB(1, 1, 1)
c.setLineWidth(2.4 * PX)
c.drawPath(p, stroke=1, fill=1)

# Shaded valley crease
p2 = c.beginPath()
p2.moveTo(cx + 75 * s, cy + 12 * s)
p2.lineTo(cx - 32 * s, cy + 2 * s)
p2.lineTo(cx - 44 * s, cy - 16 * s)
p2.close()
c.setFillColorRGB(0.8, 0.8, 0.8)
c.drawPath(p2, stroke=1, fill=1)

c.setFillColorRGB(0.08, 0.08, 0.08)
c.setFont("Helvetica-Bold", 48)
c.drawCentredString(W / 2, H - 700 * PX, "K A Z E O R I")

c.setFont("Helvetica-Oblique", 18)
c.drawCentredString(W / 2, H - 770 * PX, "Origami Paperwind")

c.setFont("Helvetica", 16)
c.drawCentredString(W / 2, H - 880 * PX, "The game is starting. This takes about 15 seconds.")
c.drawCentredString(W / 2, H - 940 * PX, "Tap Exit in-game to return to your files.")

c.setFont("Helvetica", 11)
c.drawCentredString(W / 2, H - 1340 * PX, "Please don't write on the squares: they tell the tablet to start Kazeori.")

# 12-square launch marker
c.setFillColorRGB(0, 0, 0)
for k, bit in enumerate(MARK):
    if bit == "1":
        c.rect((X0 + k * STEP) * PX, H - (Y + STEP / 2) * PX, STEP * PX, STEP * PX, stroke=0, fill=1)

c.save()
print("Wrote", sys.argv[1])
