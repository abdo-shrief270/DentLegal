#!/usr/bin/env python3
"""A synthetic examination sheet for the demo and screenshots (invented name, ID and mobile; no real patient).

The five value areas sit where FakeOcrRepository.demoFields puts its boxes (normalised to a 1800 × 2400 portrait
page), each 0.065 high at x = 0.36: name at y 0.18, national ID at 0.26, mobile at 0.34, age at 0.42 (an explicit
age next to «العمر», never a birth date) and file number at 0.50. The file number is left blank, as the fake reports
it unread.

    python3 tool/gen_exam_sheet.py /path/to/sheet.png   # needs Pillow with Raqm (Arabic shaping); uses the app's Tajawal
    python3 tool/gen_exam_sheet.py /path/to/sheet.png --store   # the store screenshots' copy: the demo clinic's name, no «sample» marks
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


def main(out, store=False):
    img = Image.new("RGB", (W, H), (252, 251, 247))
    d = ImageDraw.Draw(img)
    d.rectangle((60, 60, W - 60, 330), outline=(40, 60, 120), width=6)
    rtl(d, W - 110, 95, "مجمع ابتسامة الطبي" if store else "عيادة الأسنان التجريبية", 84, (40, 60, 120), bold=True)
    rtl(d, W - 110, 215, "ورقة الفحص" if store else "ورقة الفحص — نموذج تجريبي", 50, (90, 90, 90))
    d.text((110, 120), "IBTISAMA MEDICAL" if store else "DEMO DENTAL CLINIC", fill=(40, 60, 120), font=font(56, bold=True))
    d.text((110, 215), "Examination sheet" if store else "Examination sheet (sample)", fill=(90, 90, 90), font=font(40))
    rows = [("الاسم", "Name", 0.18, 0.5, "سلمى فهد العتيبي", True), ("رقم الهوية", "ID No", 0.26, 0.38, "1098765431", False),
            ("الجوال", "Mobile", 0.34, 0.4, "0500000123", False), ("العمر", "Age", 0.42, 0.15, "34", False),
            ("رقم الملف", "File No", 0.50, 0.3, "", False)]
    for ar, en, y, w, value, arabic in rows:
        x0, y0, x1, y1 = box(0.36, y, w, 0.065)
        rtl(d, W - 90, y0 + 36, ar, 54, (30, 30, 30), bold=True)
        d.text((110, y0 + 41), en, fill=(30, 30, 30), font=font(50))
        d.line((x0, y1 - 8, x1, y1 - 8), fill=(120, 120, 120), width=3)
        if value and arabic:
            rtl(d, x1 - 20, y0 + 18, value, 72, (10, 20, 60))
        elif value:
            d.text((x0 + 20, y0 + 26), value, fill=(10, 20, 60), font=font(72))
    # Clinical notes the app never shows.
    rtl(d, W - 110, int(0.6 * H), "الشكوى الرئيسية والفحص السريري", 52, (30, 30, 30), bold=True)
    for i in range(8):
        yy = int((0.67 + i * 0.035) * H)
        d.line((110, yy, W - 110, yy), fill=(200, 200, 200), width=2)
    rtl(d, W - 130, int(0.67 * H) - 60, "ألم في الضرس السفلي الأيمن منذ أسبوع" + ("" if store else " (نص تجريبي)"), 44, (70, 70, 110))
    img.save(out)


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if a != "--store"]
    main(args[0] if args else "exam_sheet_demo.png", store="--store" in sys.argv[1:])
