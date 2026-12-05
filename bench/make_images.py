"""Generate the two synthetic test images used by the vision items (no real patient data).
Run:  python make_images.py   ->  images/lab_report.png, images/qc_chart.png
"""
import os, random
from PIL import Image, ImageDraw, ImageFont
random.seed(11)
os.makedirs("images", exist_ok=True)

def font(sz, bold=False):
    names = ["DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf", "LiberationSans-Regular.ttf"]
    for d in ["/usr/share/fonts/truetype/dejavu/", "/usr/share/fonts/truetype/liberation/", "C:/Windows/Fonts/"]:
        for n in names:
            try:
                return ImageFont.truetype(d + n, sz)
            except Exception:
                pass
    return ImageFont.load_default()

# ---- 1. synthetic lab report (table of results) ----
im = Image.new("RGB", (640, 380), "white"); d = ImageDraw.Draw(im)  # 1-bit output keeps the file tiny
d.text((20, 14), "SAMPLE LAB REPORT  (SYNTHETIC, NOT A REAL PATIENT)", fill="black", font=font(17, True))
d.line((20, 44, 620, 44), fill="black", width=2)
hdr = ["Test", "Result", "Unit", "Reference", "Flag"]
xs = [20, 190, 290, 370, 540]
for x, h in zip(xs, hdr):
    d.text((x, 54), h, fill="black", font=font(15, True))
rows = [("Hemoglobin", "9.8", "g/dL", "13.0 - 17.0", "LOW"),
        ("WBC", "7.2", "x10^9/L", "4.0 - 11.0", ""),
        ("Platelets", "410", "x10^9/L", "150 - 400", "HIGH"),
        ("MCV", "71", "fL", "80 - 100", "LOW"),
        ("Glucose (fasting)", "5.4", "mmol/L", "3.9 - 5.6", ""),
        ("Creatinine", "82", "umol/L", "60 - 110", "")]
y = 84
for r in rows:
    for x, t in zip(xs, r):
        d.text((x, y), t, fill="black", font=font(15))
    y += 40
d.line((20, y, 620, y), fill="black", width=1)
d.text((20, y + 10), "Specimen ID: DEMO-0001   Sample report for software testing only", fill="black", font=font(12))
im.convert("L").point(lambda v: 255 if v > 150 else 0).convert("1", dither=Image.Dither.NONE).save("images/lab_report.png", optimize=True)

# ---- 2. synthetic Levey-Jennings QC chart ----
W, H = 640, 360
im = Image.new("RGB", (W, H), "white"); d = ImageDraw.Draw(im)
L, R, T, B = 60, 620, 40, 320
mean, sd = 100.0, 2.0
def ypx(v): return B - (v - (mean - 4 * sd)) / (8 * sd) * (B - T)
def xpx(day): return L + (day - 1) / 19 * (R - L)
d.text((L, 10), "QC level 1 - glucose (synthetic)", fill="black", font=font(15, True))
for k, col in [(-3, "red"), (-2, "orange"), (-1, "gray"), (0, "green"), (1, "gray"), (2, "orange"), (3, "red")]:
    d.line((L, ypx(mean + k * sd), R, ypx(mean + k * sd)), fill=col, width=1)
    d.text((8, ypx(mean + k * sd) - 8), ("mean" if k == 0 else f"{k:+d}SD"), fill=col, font=font(12))
vals = [random.gauss(mean, 0.7 * sd) for _ in range(20)]
vals[13] = mean + 3.6 * sd   # day 14 is the only point beyond +3SD
vals = [min(max(v, mean - 2.4 * sd), mean + 1.8 * sd) if i != 13 else v for i, v in enumerate(vals)]
pts = [(xpx(i + 1), ypx(v)) for i, v in enumerate(vals)]
d.line(pts, fill="blue", width=2)
for (x, yy) in pts:
    d.ellipse((x - 4, yy - 4, x + 4, yy + 4), fill="blue")
for day in (1, 5, 10, 15, 20):
    d.text((xpx(day) - 6, B + 6), str(day), fill="black", font=font(12))
d.text((L + 200, B + 24), "Day", fill="black", font=font(13))
im.quantize(colors=8, dither=Image.Dither.NONE).save("images/qc_chart.png", optimize=True)
print("ok")
