#!/usr/bin/env python3
"""A synthetic examination sheet for the demo and screenshots (invented name and ID; no real patient).

The three value areas sit where FakeOcrRepository.demoFields puts its boxes (normalised to a 1800 × 2400 portrait
page): name at (0.36, 0.215), national ID at (0.36, 0.315), file number at (0.36, 0.415), each 0.07 high. The file
number is left blank, as the fake reports it unread.

    python3 tool/gen_exam_sheet.py /path/to/sheet.png   # needs Pillow with Raqm (Arabic shaping); uses the app's Tajawal
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

W, H = 1800, 2400


FONTS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "fonts")


def font(size, bold=False):
    return ImageFont.truetype(os.path.join(FONTS, "Tajawal-Bold.ttf" if bold else "Tajawal-Regular.ttf"), size)


def rtl(d, right, y, text, size, fill, bold=False):
    f = font(size, bold)
    w = d.textlength(text, font=f, direction="rtl")
    d.text((right - w, y), text, fill=fill, font=f, direction="rtl")


def box(x, y, w, h):
    return (int(x * W), int(y * H), int((x + w) * W), int((y + h) * H))


def main(out):
    img = Image.new("RGB", (W, H), (252, 251, 247))
    d = ImageDraw.Draw(img)
    d.rectangle((60, 60, W - 60, 330), outline=(40, 60, 120), width=6)
    rtl(d, W - 110, 95, "عيادة الأسنان التجريبية", 84, (40, 60, 120), bold=True)
    rtl(d, W - 110, 215, "ورقة الفحص — نموذج تجريبي", 50, (90, 90, 90))
    d.text((110, 120), "DEMO DENTAL CLINIC", fill=(40, 60, 120), font=font(56, bold=True))
    d.text((110, 215), "Examination sheet (sample)", fill=(90, 90, 90), font=font(40))
    rows = [("الاسم", "Name", 0.215, 0.5, "سلمى فهد العتيبي", True), ("رقم الهوية", "ID No", 0.315, 0.38, "1098765431", False),
            ("رقم الملف", "File No", 0.415, 0.3, "", False)]
    for ar, en, y, w, value, arabic in rows:
        x0, y0, x1, y1 = box(0.36, y, w, 0.07)
        rtl(d, W - 90, y0 + 40, ar, 54, (30, 30, 30), bold=True)
        d.text((110, y0 + 45), en, fill=(30, 30, 30), font=font(50))
        d.line((x0, y1 - 8, x1, y1 - 8), fill=(120, 120, 120), width=3)
        if value and arabic:
            rtl(d, x1 - 20, y0 + 22, value, 76, (10, 20, 60))
        elif value:
            d.text((x0 + 20, y0 + 30), value, fill=(10, 20, 60), font=font(76))
    # Clinical notes the app never shows.
    rtl(d, W - 110, int(0.53 * H), "الشكوى الرئيسية والفحص السريري", 52, (30, 30, 30), bold=True)
    for i in range(10):
        yy = int((0.6 + i * 0.035) * H)
        d.line((110, yy, W - 110, yy), fill=(200, 200, 200), width=2)
    rtl(d, W - 130, int(0.6 * H) - 60, "ألم في الضرس السفلي الأيمن منذ أسبوع (نص تجريبي)", 44, (70, 70, 110))
    img.save(out)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "exam_sheet_demo.png")
